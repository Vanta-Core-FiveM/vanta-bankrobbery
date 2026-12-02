-- vanta-bankrobbery server. It owns every bank: whether its vault is open and until when, the card doors,
-- thermite gates and lockers, the power stations and the alarms. Clients only ask to start a step at a spot
-- and say when it's done; the server checks police on duty, the distance to that exact spot, the items, the
-- timing, cooldowns and attempts, takes the items, rolls the loot and alerts the police itself.

Core = exports['vanta-core']:GetCoreObject()
AddEventHandler('Vanta:Server:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

local banks = {}        -- [bankId] = see newState()
local stations = {}     -- [index] = true when blown
local active = nil      -- the bank being robbed: only one at a time (the global cooldown)
local pending = {}      -- [src] = { kind, bank, index, startedAt, duration, coords }
local lastStart = {}    -- [src] = ms
local alertAt = {}      -- [bankId] = ms
local blackout = false
local stationToken = 0

local BR = {}
BankRobbery = BR -- for the tests

local function now() return GetGameTimer() end
local function inventory() return exports[Core.Config.Integrations and Core.Config.Integrations.Inventory or 'vanta-inventory'] end

local function notify(src, key, kind, subs)
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'primary')
end

local function itemBox(src, name, kind)
    local item = Core.Shared.Items[name]
    if item then TriggerClientEvent('vanta-inventory:client:ItemBox', src, item, kind) end
end

local function hasItem(src, name)
    local ok, has = pcall(function() return inventory():HasItem(src, name, 1) end)
    return ok and has == true
end

local function removeItem(src, name)
    local ok, removed = pcall(function() return inventory():RemoveItem(src, name, 1, false, 'vanta-bankrobbery') end)
    if ok and removed then itemBox(src, name, 'remove') end
    return ok and removed == true
end

local function addItem(src, name, amount, info)
    local ok, added = pcall(function() return inventory():AddItem(src, name, amount, false, info, 'vanta-bankrobbery') end)
    if ok and added then itemBox(src, name, 'add') end
    return ok and added
end

local function coordsOf(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

--- Is the player within Config.Distance (plus a little for lag) of this spot?
local function near(src, spot)
    local pos = coordsOf(src)
    return pos ~= nil and spot ~= nil and #(pos - spot) <= Config.Distance + 1.0
end

local function enoughPolice(src, needed)
    if Core.Functions.GetDutyCount(Config.PoliceJob) >= needed then return true end
    notify(src, 'error.minimum_police_required', 'error', { police = needed })
    return false
end

local function bankType(id) return Config.BankTypes[Config.Banks[id].type] end

-- ── State ──────────────────────────────────────────────────────────────────

local function newState(id)
    local s = { open = false, cardUsed = false, alarm = true, fails = 0, lockedUntil = 0, token = 0, lockers = {}, gates = {} }
    for i in ipairs(Config.Banks[id].lockers) do s.lockers[i] = { opened = false } end
    return s
end

for id in pairs(Config.Banks) do banks[id] = newState(id) end

--- What clients see of a bank: enough to show doors and prompts, nothing that grants anything.
function BR.Public(id)
    local s = banks[id]
    local lockers = {}
    for i, l in ipairs(s.lockers) do lockers[i] = l.opened and 'open' or (l.busyBy and 'busy' or nil) end
    local gates = {}
    for i, g in pairs(s.gates) do gates[i] = g end
    return { open = s.open, cardUsed = s.cardUsed, alarm = s.alarm, lockers = lockers, gates = gates }
end

local function sync(id)
    TriggerClientEvent('vanta-bankrobbery:client:Bank', -1, id, BR.Public(id))
end

function BR.State(id) return banks[id] end -- for the tests
function BR.Active() return active end
function BR.Station(i) return stations[i] == true end

local function alert(src, id)
    local s, bank = banks[id], Config.Banks[id]
    if not s.alarm then return end
    local t = now()
    if alertAt[id] and t - alertAt[id] < Config.AlertCooldown * 60000 then return end
    alertAt[id] = t
    TriggerEvent(Config.PoliceAlertEvent, src, Lang:t('alert.' .. bank.type, { bank = bank.label }), bank.vault or bank.hack)
end

--- Closes a bank again: vault, doors, gates and lockers.
function BR.Reset(id)
    local s, bank = banks[id], Config.Banks[id]
    local robber = s.robber and Core.Functions.GetPlayer(s.robber) and s.robber or nil
    if bank.card and s.cardUsed then Config.Hooks.SetDoor(bank.card.doorId, true, robber) end
    for i, gate in ipairs(bank.thermite or {}) do
        if s.gates[i] then Config.Hooks.SetDoor(gate.doorId, true, robber) end
    end
    local wasHit = s.open or s.cardUsed
    local alarm = s.alarm
    banks[id] = newState(id)
    banks[id].alarm = alarm
    banks[id].token = s.token + 1
    if active == id then active = nil end
    for src, p in pairs(pending) do if p.bank == id then pending[src] = nil end end
    sync(id)
    if wasHit then Config.Hooks.OnRobberyEnd(id) end
end

--- The bank has been hit: it is now the active robbery, and resets after its time.
local function hit(id, src)
    local s = banks[id]
    if active ~= id then
        active = id
        s.robber = src
        s.token = s.token + 1
        local token = s.token
        SetTimeout(bankType(id).resetMinutes * 60000, function()
            if banks[id].token == token then BR.Reset(id) end
        end)
        Config.Hooks.OnRobberyStart(id)
    end
end

local function openVault(id, src)
    local s, bank = banks[id], Config.Banks[id]
    hit(id, src)
    s.open = true
    if bank.card and bank.card.opensVault then
        s.cardUsed = true
        Config.Hooks.SetDoor(bank.card.doorId, false, src)
    end
    sync(id)
end

--- Is another bank being robbed? (Then this one stays locked.)
local function busyElsewhere(src, id)
    if active ~= nil and active ~= id then
        notify(src, 'error.security_lock_active', 'error')
        return true
    end
    return false
end

-- ── Fire (thermite) ────────────────────────────────────────────────────────

local function fire(coords)
    TriggerClientEvent('vanta-bankrobbery:client:Fire', -1, coords, math.random(Config.Thermite.FireTime[1], Config.Thermite.FireTime[2]))
end

-- ── Power stations ─────────────────────────────────────────────────────────

--- spec: a station number, a list (all of them down) or a list of lists (all of any one group down)
function BR.StationsDown(spec)
    if type(spec) == 'number' then return stations[spec] == true end
    if type(spec) ~= 'table' or #spec == 0 then return false end
    if type(spec[1]) == 'table' then
        for _, group in ipairs(spec) do
            if BR.StationsDown(group) then return true end
        end
        return false
    end
    for _, i in ipairs(spec) do
        if not stations[i] then return false end
    end
    return true
end

local function setAlarms(on)
    for id in pairs(banks) do
        if banks[id].alarm ~= on then
            banks[id].alarm = on
            sync(id)
        end
    end
end

local function setBlackout(on)
    blackout = on
    if GetResourceState('vanta-weathersync') == 'started' or GetResourceState('qb-weathersync') == 'started' then
        pcall(function() exports['vanta-weathersync']:setBlackout(on) end)
    end
    Config.Hooks.OnBlackout(on)
end

--- Repairs every station: alarms and cameras come back.
function BR.RepairStations()
    stations = {}
    TriggerClientEvent('vanta-bankrobbery:client:Stations', -1, stations)
    if blackout then setBlackout(false) else Config.Hooks.OnBlackout(false) end
    setAlarms(true)
end

local function stationsChanged()
    TriggerClientEvent('vanta-bankrobbery:client:Stations', -1, stations)
    stationToken = stationToken + 1
    local token = stationToken
    local count = 0
    for _ in pairs(stations) do count = count + 1 end
    if count >= Config.HitsNeeded then
        if not blackout then
            setBlackout(true)
            setAlarms(false)
            SetTimeout(Config.BlackoutMinutes * 60000, function()
                if token == stationToken then BR.RepairStations() end
            end)
        end
        return
    end
    local cameras = {}
    for k, v in pairs(Config.CameraHits) do
        local types = type(v.type) == 'table' and v.type or { v.type }
        for _, t in ipairs(types) do
            if t == 'police' and BR.StationsDown(v.stationsToHitPolice) then cameras[#cameras + 1] = k end
            if t == 'bank' and banks[k] and banks[k].alarm and BR.StationsDown(v.stationsToHitBank) then
                banks[k].alarm = false
                sync(k)
            end
        end
    end
    if #cameras > 0 then Config.Hooks.OnPoliceCameraHit(cameras) end
    SetTimeout(Config.StationResetMinutes * 60000, function()
        if token == stationToken then BR.RepairStations() end
    end)
end

-- ── Loot ───────────────────────────────────────────────────────────────────

--- Rolls a locker's contents from Config.Loot: a list of { item, amount, info }.
function BR.RollLoot(name)
    local loot = Config.Loot[name]
    if not loot then return {} end
    if math.random() * 100 < (loot.weaponChance or 0) and loot.weapons and #loot.weapons > 0 then
        return { { item = loot.weapons[math.random(1, #loot.weapons)], amount = 1 } }
    end
    local roll = math.random(1, 100)
    for _, tier in ipairs(loot.tiers) do
        if roll <= tier.upTo then
            local option = tier.options[math.random(1, #tier.options)]
            local out = {}
            for _, g in ipairs(option) do
                local info
                if g.worth then info = { worth = math.random(g.worth[1], g.worth[2]) } end
                if g.crypto then info = { crypto = math.random(g.crypto[1], g.crypto[2]) } end
                out[#out + 1] = { item = g.item, amount = math.random(g.min or 1, g.max or g.min or 1), info = info }
            end
            return out
        end
    end
    return {}
end

local function giveLoot(src, list)
    for _, g in ipairs(list) do
        local shared = Core.Shared.Items[g.item]
        if shared and shared.unique and g.amount > 1 then
            for _ = 1, g.amount do addItem(src, g.item, 1, g.info) end -- unique items: one per slot
        else
            addItem(src, g.item, g.amount, g.info)
        end
    end
end

-- ── Steps ──────────────────────────────────────────────────────────────────
-- Each step: spot(bankId, index) -> coords; check(src, bankId, index) -> duration, difficulty (or nil);
-- finish(src, p, success). The server re-checks the spot and the state on finish.

local STEPS = {}

STEPS.hack = {
    spot = function(id) return Config.Banks[id] and Config.Banks[id].hack end,
    check = function(src, id)
        local s, bank = banks[id], Config.Banks[id]
        if s.open then return notify(src, 'error.bank_already_open', 'error') end
        if busyElsewhere(src, id) then return nil end
        if s.lockedUntil > now() then return notify(src, 'error.security_lock_active', 'error') end
        if bank.card and not bank.card.opensVault and not s.cardUsed then return notify(src, 'error.door_first', 'error') end
        if not enoughPolice(src, bankType(id).police) then return nil end
        for _, item in ipairs(Config.Hack.Items) do
            if not hasItem(src, item) then return notify(src, 'error.missing_item', 'error') end
        end
        return math.random(Config.Hack.Time[1], Config.Hack.Time[2]), Config.Hack.Difficulty
    end,
    finish = function(src, p, success)
        local id = p.bank
        local s = banks[id]
        if s.open or (active ~= nil and active ~= id) then return end
        for _, item in ipairs(Config.Hack.Items) do
            if not hasItem(src, item) then return notify(src, 'error.missing_item', 'error') end
        end
        for _, item in ipairs(Config.Hack.Items) do removeItem(src, item) end -- used up either way
        alert(src, id)
        if success then
            openVault(id, src)
            notify(src, 'success.vault_open', 'success')
        else
            s.fails = s.fails + 1
            if s.fails >= Config.Hack.MaxFails then
                s.fails = 0
                s.lockedUntil = now() + Config.Hack.LockoutMinutes * 60000
                notify(src, 'error.security_lock_active', 'error')
            else
                notify(src, 'error.hack_failed', 'error')
            end
        end
    end,
}

STEPS.card = {
    spot = function(id) return Config.Banks[id] and Config.Banks[id].card and Config.Banks[id].card.coords end,
    check = function(src, id)
        local s, card = banks[id], Config.Banks[id].card
        if s.cardUsed or s.open then return notify(src, 'error.bank_already_open', 'error') end
        if busyElsewhere(src, id) then return nil end
        if not enoughPolice(src, bankType(id).police) then return nil end
        if not hasItem(src, card.item) then return notify(src, 'error.missing_item', 'error') end
        return math.random(Config.Card.Time[1], Config.Card.Time[2])
    end,
    finish = function(src, p)
        local id = p.bank
        local s, card = banks[id], Config.Banks[id].card
        if s.cardUsed or s.open or (active ~= nil and active ~= id) then return end
        if not removeItem(src, card.item) then return notify(src, 'error.missing_item', 'error') end
        alert(src, id)
        if card.opensVault then
            openVault(id, src)
            notify(src, 'success.vault_open', 'success')
        else
            hit(id, src)
            s.cardUsed = true
            Config.Hooks.SetDoor(card.doorId, false, src)
            sync(id)
            notify(src, 'success.door_has_opened', 'success')
        end
    end,
}

local function thermiteCheck(src)
    if not hasItem(src, Config.Thermite.Item) then return notify(src, 'error.missing_item', 'error') end
    if Config.Thermite.Ignition and not hasItem(src, Config.Thermite.Ignition) then return notify(src, 'error.missing_ignition_source', 'error') end
    if not enoughPolice(src, Config.Thermite.Police) then return nil end
    return Config.Thermite.Time, Config.Thermite.Difficulty
end

-- Burning a gate inside an open bank
STEPS.gate = {
    spot = function(id, i)
        local gates = Config.Banks[id] and Config.Banks[id].thermite
        return gates and gates[i] and gates[i].coords
    end,
    check = function(src, id, i)
        local s = banks[id]
        if not s.open then return notify(src, 'error.vault_closed', 'error') end
        if s.gates[i] then return notify(src, 'error.gate_open', 'error') end
        return thermiteCheck(src)
    end,
    finish = function(src, p, success)
        local s = banks[p.bank]
        if not s.open or s.gates[p.index] then return end
        if not removeItem(src, Config.Thermite.Item) then return notify(src, 'error.missing_item', 'error') end
        if success then
            s.gates[p.index] = true
            fire(p.coords)
            Config.Hooks.SetDoor(Config.Banks[p.bank].thermite[p.index].doorId, false, src)
            sync(p.bank)
            notify(src, 'success.door_has_opened', 'success')
        else
            fire(coordsOf(src) or p.coords)
            notify(src, 'error.thermite_failed', 'error')
        end
    end,
}

-- Blowing a power station's fuses
STEPS.station = {
    spot = function(_, i) return Config.PowerStations[i] end,
    check = function(src, _, i)
        if stations[i] then return notify(src, 'error.fuses_already_blown', 'error') end
        return thermiteCheck(src)
    end,
    finish = function(src, p, success)
        if stations[p.index] then return end
        if not removeItem(src, Config.Thermite.Item) then return notify(src, 'error.missing_item', 'error') end
        if success then
            stations[p.index] = true
            fire(p.coords)
            notify(src, 'success.fuses_are_blown', 'success')
            stationsChanged()
        else
            fire(coordsOf(src) or p.coords)
            notify(src, 'error.thermite_failed', 'error')
        end
    end,
}

-- Breaking a safety deposit locker open
STEPS.locker = {
    spot = function(id, i) return Config.Banks[id] and Config.Banks[id].lockers[i] end,
    check = function(src, id, i)
        local s, t = banks[id], bankType(id)
        local locker = s.lockers[i]
        if not s.open then return notify(src, 'error.vault_closed', 'error') end
        if locker.opened then return notify(src, 'error.locker_empty', 'error') end
        if locker.busyBy and locker.busyBy ~= src then return notify(src, 'error.in_use', 'error') end
        if not enoughPolice(src, t.police) then return nil end
        if t.drill and not hasItem(src, 'drill') then return notify(src, 'error.safe_too_strong', 'error') end
        locker.busyBy = src
        sync(id)
        return math.random(t.lockerTime[1], t.lockerTime[2])
    end,
    finish = function(src, p)
        local s = banks[p.bank]
        local locker = s.lockers[p.index]
        locker.busyBy = nil
        if not s.open or locker.opened then return sync(p.bank) end
        if bankType(p.bank).drill and not hasItem(src, 'drill') then return sync(p.bank) end
        locker.opened = true
        sync(p.bank)
        giveLoot(src, BR.RollLoot(bankType(p.bank).loot))
        notify(src, 'success.success_message', 'success')
        if GetResourceState('vanta-hud') == 'started' then
            pcall(function() exports['vanta-hud']:GainStress(src, math.random(Config.LockerStress[1], Config.LockerStress[2])) end)
        end
    end,
}

local function freeLocker(p)
    if p and p.kind == 'locker' then
        local locker = banks[p.bank].lockers[p.index]
        if locker then locker.busyBy = nil end
        sync(p.bank)
    end
end

--- Starts a step. Returns its duration (ms) and skill check difficulty, or nil if it isn't allowed.
function BR.Start(src, kind, id, index)
    local step = STEPS[kind]
    if not step or not Core.Functions.GetPlayer(src) then return nil end
    if kind ~= 'station' and not Config.Banks[id] then return nil end
    index = tonumber(index)
    local spot = step.spot(id, index)
    if not spot or pending[src] then return nil end
    if lastStart[src] and now() - lastStart[src] < 1000 then return nil end
    lastStart[src] = now()
    if not near(src, spot) then return nil end
    local duration, difficulty = step.check(src, id, index)
    if not duration then return nil end
    pending[src] = { kind = kind, bank = id, index = index, startedAt = now(), duration = duration, coords = spot }
    return duration, difficulty
end

--- Finishes it: only after the time has passed and still at the same spot.
function BR.Finish(src, kind, success)
    local p = pending[src]
    pending[src] = nil
    if not p then return false end
    if p.kind ~= kind or now() - p.startedAt < p.duration - 300 or not near(src, p.coords) then
        freeLocker(p)
        return false
    end
    STEPS[kind].finish(src, p, success == true)
    return true
end

function BR.Cancel(src)
    freeLocker(pending[src])
    pending[src] = nil
end

--- Starts a step and tells the client to play it.
function BR.Begin(src, kind, id, index)
    local duration, difficulty = BR.Start(src, kind, id, index)
    if duration then TriggerClientEvent('vanta-bankrobbery:client:Step', src, kind, id, tonumber(index), duration, difficulty) end
    return duration
end

RegisterNetEvent('vanta-bankrobbery:server:Start', function(kind, id, index)
    BR.Begin(source, kind, id, index)
end)

RegisterNetEvent('vanta-bankrobbery:server:Finish', function(kind, success)
    BR.Finish(source, kind, success)
end)

RegisterNetEvent('vanta-bankrobbery:server:Cancel', function()
    BR.Cancel(source)
end)

AddEventHandler('playerDropped', function()
    local src = source
    BR.Cancel(src)
    lastStart[src] = nil
end)

Core.Functions.CreateCallback('vanta-bankrobbery:server:GetState', function(_, cb)
    local list = {}
    for id in pairs(banks) do list[id] = BR.Public(id) end
    cb(list, stations)
end)

-- ── Using items at a spot ──────────────────────────────────────────────────

--- The closest spot of these kinds the player is standing at, as kind, bankId, index.
function BR.SpotHere(src, kinds)
    for _, kind in ipairs(kinds) do
        if kind == 'station' then
            for i, c in ipairs(Config.PowerStations) do
                if near(src, c) then return kind, nil, i end
            end
        else
            for id, bank in pairs(Config.Banks) do
                if kind == 'card' and bank.card and near(src, bank.card.coords) then return kind, id end
                if kind == 'gate' then
                    for i, gate in ipairs(bank.thermite or {}) do
                        if near(src, gate.coords) then return kind, id, i end
                    end
                end
            end
        end
    end
end

if Config.UsableItems then
    Core.Functions.CreateUseableItem('thermite', function(source)
        local kind, id, index = BR.SpotHere(source, { 'gate', 'station' })
        if kind then BR.Begin(source, kind, id, index) end
    end)
    for _, item in ipairs({ 'security_card_01', 'security_card_02' }) do
        Core.Functions.CreateUseableItem(item, function(source)
            local _, id = BR.SpotHere(source, { 'card' })
            if id and Config.Banks[id].card.item == item then BR.Begin(source, 'card', id) end
        end)
    end
end

-- ── Admin ──────────────────────────────────────────────────────────────────

Core.Commands.Add('resetbanks', Lang:t('commands.resetbanks'), {}, false, function(source)
    for id in pairs(Config.Banks) do BR.Reset(id) end
    BR.RepairStations()
    if source and source > 0 then notify(source, 'success.banks_reset', 'success') end
end, 'admin')

exports('IsRobberyActive', function() return active ~= nil end)
exports('GetActiveBank', function() return active end)
