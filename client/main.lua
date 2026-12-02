-- vanta-bankrobbery client: prompts at the panels, card readers, gates, lockers and fuse boxes, the animations
-- and timers the server hands out, vault doors and fires. Every decision is made by the server.

local Banks = {}     -- [bankId] = public state from the server
local Stations = {}  -- [index] = true when blown
local fires = {}

local function state(id) return Banks[id] or {} end

local function refresh()
    Core.Functions.TriggerCallback('vanta-bankrobbery:server:GetState', function(list, stations)
        Banks = list or {}
        Stations = stations or {}
    end)
end

RegisterNetEvent('Vanta:Client:OnPlayerLoaded', refresh)
AddEventHandler('onResourceStart', function(name)
    if name == GetCurrentResourceName() and LocalPlayer.state.isLoggedIn then refresh() end
end)

-- ── Vault doors ────────────────────────────────────────────────────────────

local animating = {}

local function vaultObject(bank)
    local c = bank.vault
    return GetClosestObjectOfType(c.x, c.y, c.z, bank.vaultSearch or 5.0, bank.object, false, false, false)
end

-- Swings the vault door open over a few seconds
local function swingOpen(id)
    local bank = Config.Banks[id]
    if animating[id] or #(GetEntityCoords(PlayerPedId()) - bank.vault) > 60.0 then return end
    local object = vaultObject(bank)
    if object == 0 then return end
    animating[id] = true
    CreateThread(function()
        local from, to = bank.heading.closed, bank.heading.open
        local step = from > to and -0.5 or 0.5
        local h = from
        while (step < 0 and h > to) or (step > 0 and h < to) do
            h = h + step
            SetEntityHeading(object, h)
            Wait(10)
        end
        SetEntityHeading(object, to)
        animating[id] = nil
    end)
end

RegisterNetEvent('vanta-bankrobbery:client:Bank', function(id, data)
    if not Config.Banks[id] or type(data) ~= 'table' then return end
    local wasOpen = state(id).open
    Banks[id] = data
    if data.open and not wasOpen then swingOpen(id) end
end)

RegisterNetEvent('vanta-bankrobbery:client:Stations', function(list)
    Stations = type(list) == 'table' and list or {}
end)

-- Keeps the vault doors of nearby banks where the server says they are
CreateThread(function()
    while true do
        local pos = GetEntityCoords(PlayerPedId())
        for id, bank in pairs(Config.Banks) do
            if not animating[id] and #(pos - bank.vault) < 50.0 then
                local object = vaultObject(bank)
                if object ~= 0 then
                    SetEntityHeading(object, state(id).open and bank.heading.open or bank.heading.closed)
                end
            end
        end
        Wait(1000)
    end
end)

-- ── Fire ───────────────────────────────────────────────────────────────────

RegisterNetEvent('vanta-bankrobbery:client:Fire', function(coords, duration)
    if type(coords) ~= 'vector3' and type(coords) ~= 'table' then return end
    local c = vector3(coords.x, coords.y, coords.z)
    if #(c - GetEntityCoords(PlayerPedId())) > 100.0 then return end
    local mine = {}
    for _ = 1, math.random(1, 7) do
        mine[#mine + 1] = StartScriptFire(c.x, c.y, c.z - 0.9, 24, false)
    end
    fires[#fires + 1] = mine
    SetTimeout(tonumber(duration) or 12000, function()
        for _, f in ipairs(mine) do RemoveScriptFire(f) end
    end)
end)

-- ── Steps ──────────────────────────────────────────────────────────────────

local function leaveEvidence()
    if math.random(1, 100) > Config.EvidenceChance then return end
    local ok, gloves = pcall(function() return Core.Functions.IsWearingGloves() end)
    if ok and gloves then return end
    TriggerServerEvent('evidence:server:CreateFingerDrop')
end

local HACK_ANIM = { dict = 'anim@gangops@facility@servers@', clip = 'hotwire', flags = 1 }
local DRILL = {
    anim = { dict = 'anim@heists@fleeca_bank@drilling', clip = 'drill_straight_idle', flags = 1 },
    prop = { model = 'hei_prop_heist_drill', bone = 57005, coords = vec3(0.14, 0.0, -0.01), rotation = vec3(90.0, -90.0, 180.0) },
}
local THERMITE_ANIM = { dict = 'weapon@w_sp_jerrycan', clip = 'fire', flags = 49 }

local LOOKS = {
    hack = { label = 'general.connecting_hacking_device', anim = HACK_ANIM, skill = 'general.skill_hack' },
    card = { label = 'general.validating_bankcard', anim = HACK_ANIM },
    gate = { label = 'general.placing_thermite', anim = THERMITE_ANIM, skill = 'general.skill_thermite' },
    station = { label = 'general.placing_thermite', anim = THERMITE_ANIM, skill = 'general.skill_thermite' },
    locker = { label = 'general.breaking_open_safe', anim = HACK_ANIM },
}

-- The server accepted a step: play it for as long as it said, then the skill check if there is one
RegisterNetEvent('vanta-bankrobbery:client:Step', function(kind, id, _, duration, difficulty)
    local look = LOOKS[kind]
    if not look or Util.Busy() then return TriggerServerEvent('vanta-bankrobbery:server:Cancel') end
    leaveEvidence()
    local anim, prop = look.anim, nil
    if kind == 'locker' and Config.Banks[id] and Config.BankTypes[Config.Banks[id].type].drill then
        anim, prop = DRILL.anim, DRILL.prop
    end
    Util.Progress({
        label = Lang:t(look.label),
        duration = tonumber(duration) or 5000,
        disableMovement = true,
        anim = anim,
        prop = prop,
    }, function()
        local success = true
        if look.skill then success = Util.SkillCheck(difficulty, Lang:t(look.skill)) end
        TriggerServerEvent('vanta-bankrobbery:server:Finish', kind, success)
    end, function()
        TriggerServerEvent('vanta-bankrobbery:server:Cancel')
        Util.Notify(Lang:t('error.cancel_message'), 'error')
    end)
end)

local function ask(kind, id, index)
    if Util.Busy() then return end
    TriggerServerEvent('vanta-bankrobbery:server:Start', kind, id, index)
end

-- ── Spots ──────────────────────────────────────────────────────────────────

CreateThread(function()
    Spots.Ready()
    for id, bank in pairs(Config.Banks) do
        local key = tostring(id)
        if bank.hack then
            Spots.Add('vbr_hack_' .. key, bank.hack, {
                label = Lang:t('general.hack_panel'), icon = 'fas fa-laptop-code',
                canInteract = function() return not state(id).open end,
                action = function() ask('hack', id) end,
            })
        end
        if bank.card then
            Spots.Add('vbr_card_' .. key, bank.card.coords, {
                label = Lang:t('general.swipe_card'), icon = 'fas fa-id-card',
                canInteract = function() return not state(id).cardUsed and not state(id).open end,
                action = function() ask('card', id) end,
            })
        end
        for i, gate in ipairs(bank.thermite or {}) do
            Spots.Add(('vbr_gate_%s_%d'):format(key, i), gate.coords, {
                label = Lang:t('general.place_thermite'), icon = 'fas fa-fire',
                canInteract = function() return state(id).open and not (state(id).gates or {})[i] end,
                action = function() ask('gate', id, i) end,
            })
        end
        for i, coords in ipairs(bank.lockers) do
            Spots.Add(('vbr_locker_%s_%d'):format(key, i), coords, {
                label = Lang:t('general.break_safe_open_option_target'), icon = 'fas fa-vault',
                canInteract = function() return state(id).open and (state(id).lockers or {})[i] == nil end,
                action = function() ask('locker', id, i) end,
            })
        end
    end
    for i, coords in ipairs(Config.PowerStations) do
        Spots.Add('vbr_station_' .. i, coords, {
            label = Lang:t('general.blow_fuses'), icon = 'fas fa-bolt',
            canInteract = function() return not Stations[i] end,
            action = function() ask('station', nil, i) end,
        })
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    Spots.RemoveAll()
    for _, mine in ipairs(fires) do
        for _, f in ipairs(mine) do RemoveScriptFire(f) end
    end
    -- leave the vault doors closed
    for id, bank in pairs(Config.Banks) do
        local object = vaultObject(bank)
        if object ~= 0 then SetEntityHeading(object, bank.heading.closed) end
        animating[id] = nil
    end
end)
