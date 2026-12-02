-- Tests for vanta-bankrobbery's server, run with stock Lua 5.4 against fake natives and a fake Vanta Core.
-- Usage (from the repo root): lua tools/test_server.lua
local failures, passes = 0, 0
local realPrint = print
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        realPrint('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or ''))
    end
end
print = function() end

local function loadFile(path)
    local f = assert(io.open(path, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')"):gsub('([%w_%.%[%]\'"]+)%s*([%+%-%*/])=%s*', '%1 = %1 %2 ')
    f:close()
    assert(load(src, '@' .. path, 't', _G))()
end

-- ── natives ──
local V = {}
V.__index = V
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__add = function(a, b) return setmetatable({ x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
vec3 = vector3
function joaat(s) local h = 0 for i = 1, #s do h = (h * 31 + s:lower():byte(i)) % 4294967296 end return h end
local now = 100000
function GetGameTimer() return now end
function CreateThread() end
function Wait() end
local timers = {}
function SetTimeout(ms, fn) timers[#timers + 1] = { at = now + ms, fn = fn } end
local function advance(ms)
    now = now + ms
    local due = {}
    for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
    for i = #due, 1, -1 do due[i].fn() end
end
function GetConvar(_, d) return d end
local rolls = {}
math.random = function(a, b)
    local r = table.remove(rolls, 1)
    if a and b then return r or a end          -- ranges: the minimum unless told otherwise
    return r or 0.5                            -- chances: 0.5 unless told otherwise
end

local peds = {}
function GetPlayerPed(id) id = tonumber(id) return peds[id] and (1000 + id) or 0 end
function GetEntityCoords(ped) return peds[ped - 1000] end
local resources = { ['vanta-weathersync'] = 'started', ['vanta-hud'] = 'started', ['qb-doorlock'] = 'started' }
function GetResourceState(name) return resources[name] or 'missing' end

local sent, alerts, doors, busyFlags = {}, {}, {}, {}
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
function TriggerEvent(name, ...)
    local a = { ... }
    if name == 'vanta-policejob:server:Alert' then alerts[#alerts + 1] = a end
    if name == 'qb-doorlock:server:updateState' then doors[#doors + 1] = { id = a[1], locked = a[2], src = a[8] } end
    if name == 'qb-scoreboard:server:SetActivityBusy' then busyFlags[a[1]] = a[2] end
end
local net, handlers = {}, {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end
local function lastSent(name, target)
    for i = #sent, 1, -1 do if sent[i].name == name and (target == nil or sent[i].target == target) then return sent[i] end end
end
local function countSent(name) local n = 0 for _, s in ipairs(sent) do if s.name == name then n = n + 1 end end return n end

-- ── fake core, inventory and other resources ──
local players, callbacks, commands, notes, usable = {}, {}, {}, {}, {}
local items, given = {}, {}
local inventory = {
    HasItem = function(_, src, name, n) return ((items[src] or {})[name] or 0) >= (n or 1) end,
    RemoveItem = function(_, src, name, n)
        if ((items[src] or {})[name] or 0) < (n or 1) then return false end
        items[src][name] = items[src][name] - (n or 1)
        return true
    end,
    AddItem = function(_, src, name, n, _, info)
        given[#given + 1] = { src = src, item = name, amount = n, info = info }
        items[src][name] = (items[src][name] or 0) + n
        return true
    end,
}
local blackoutCalls, stress = {}, {}
local onDuty = 5
local Core = {
    Functions = {}, Commands = {}, Config = { Integrations = { Inventory = 'vanta-inventory' } },
    Shared = { Items = setmetatable({ markedbills = { name = 'markedbills', unique = true }, cryptostick = { name = 'cryptostick', unique = true } },
        { __index = function(_, k) return { name = k } end }) },
}
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
function Core.Functions.CreateUseableItem(name, fn) usable[name] = fn end
function Core.Functions.GetDutyCount(job) return job == 'police' and onDuty or 0 end
function Core.Commands.Add(name, _, _, _, fn, perm) commands[name] = { fn = fn, perm = perm } end
exports = setmetatable({}, {
    __call = function(_, name, fn) _G['export_' .. name] = fn end,
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-inventory' then return inventory end
        if name == 'vanta-weathersync' then return { setBlackout = function(_, on) blackoutCalls[#blackoutCalls + 1] = on end } end
        if name == 'vanta-hud' then return { GainStress = function(_, src, n) stress[src] = (stress[src] or 0) + n end } end
    end,
})

local function join(id, pos)
    peds[id] = pos
    players[id] = { PlayerData = { citizenid = 'C' .. id, metadata = {}, job = { name = 'unemployed' } }, Functions = {} }
    items[id] = {}
end

local function from(src, name, ...) _G.source = src net[name](...) _G.source = nil end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i] end end end
local function gotItem(src, name)
    local n = 0
    for _, g in ipairs(given) do if g.src == src and g.item == name then n = n + g.amount end end
    return n
end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/main.lua')
local BR = BankRobbery

local fleeca, fleeca2 = Config.Banks[1], Config.Banks[2]
join(1, fleeca.hack)
join(2, fleeca.lockers[1])
join(3, vector3(0, 0, 0))

-- the full step a client goes through: start, wait the server's time, finish
local function doStep(src, kind, id, index, success, extraWait)
    local d = BR.Start(src, kind, id, index)
    if not d then return nil end
    advance(d + (extraWait or 0))
    BR.Finish(src, kind, success ~= false)
    return d
end

-- ── the old holes: opening a vault or looting by just asking ──
from(1, 'vanta-bankrobbery:server:Finish', 'hack', true)
check('a finish without a start opens nothing (qb-bankrobbery:server:setBankState opened a vault for anyone standing there)', not BR.State(1).open)
check('no electronickit and trojan_usb, no hack (qb checked items only on the client)', BR.Start(1, 'hack', 1) == nil)
check('and the player is told what is missing', lastNote(1).text == Lang:t('error.missing_item'))
items[1] = { electronickit = 1, trojan_usb = 1 }
onDuty = 1
advance(2000)
check('not enough police on duty: refused (qb counted cops on the client)', BR.Start(1, 'hack', 1) == nil)
onDuty = 5
peds[1] = vector3(500, 0, 0)
advance(2000)
check('hacking from far away is refused', BR.Start(1, 'hack', 1) == nil)
peds[1] = fleeca.hack
advance(2000)
check('a locker in a closed vault cannot be opened (qb gave loot to anyone at a locker)', BR.Start(2, 'locker', 1, 1) == nil)

-- ── hacking a Fleeca ──
advance(2000)
local d = BR.Start(1, 'hack', 1)
check('the server picks the hack time', d == Config.Hack.Time[1])
advance(1000)
BR.Finish(1, 'hack', true)
check('a hack finished early does nothing', not BR.State(1).open and items[1].electronickit == 1)
advance(2000)
d = BR.Start(1, 'hack', 1)
advance(d)
peds[1] = vector3(30, 30, 0) + fleeca.hack
BR.Finish(1, 'hack', true)
check('walking away before the end does nothing', not BR.State(1).open)
peds[1] = fleeca.hack
advance(2000)
doStep(1, 'hack', 1, nil, false)
check('a failed skill check still uses up the kit and the usb', items[1].electronickit == 0 and items[1].trojan_usb == 0 and not BR.State(1).open)
check('the alarm calls the police from the server, at the bank', #alerts == 1 and alerts[1][1] == 1 and alerts[1][3] == fleeca.vault)
items[1] = { electronickit = 5, trojan_usb = 5 }
advance(2000)
doStep(1, 'hack', 1, nil, true)
check('a successful hack opens the vault', BR.State(1).open and BR.Active() == 1)
check('every client is told', lastSent('vanta-bankrobbery:client:Bank').args[1] == 1 and lastSent('vanta-bankrobbery:client:Bank').args[2].open == true)
check('the alarm does not call again within the cooldown', #alerts == 1)
check('scoreboard hook', busyFlags.bankrobbery == true)
advance(2000)
check('an open vault cannot be hacked again', BR.Start(1, 'hack', 1) == nil)

-- ── one bank at a time ──
join(4, fleeca2.hack)
items[4] = { electronickit = 1, trojan_usb = 1 }
check('while one bank is being robbed the others stay locked', BR.Start(4, 'hack', 2) == nil and lastNote(4).text == Lang:t('error.security_lock_active'))

-- ── lockers ──
local before = #given
d = BR.Start(2, 'locker', 1, 1)
check('the server picks the locker time', d == Config.BankTypes.fleeca.lockerTime[1])
check('a locker being opened shows as busy', BR.Public(1).lockers[1] == 'busy')
peds[3] = fleeca.lockers[1]
check('someone else cannot work the same locker', BR.Start(3, 'locker', 1, 1) == nil and lastNote(3).text == Lang:t('error.in_use'))
advance(5000)
BR.Finish(2, 'locker', true)
check('a locker finished early gives nothing and frees it', #given == before and BR.Public(1).lockers[1] == nil)
advance(2000)
doStep(2, 'locker', 1, 1)
check('an opened locker pays from the server config (tier 1 goldchain)', gotItem(2, 'goldchain') == 5)
check('and is marked open for everyone', BR.Public(1).lockers[1] == 'open')
check('stress from vanta-hud', (stress[2] or 0) > 0)
advance(2000)
before = #given
check('the same locker cannot be looted twice (qb-bankrobbery:server:recieveItem could be sent again and again)', BR.Start(2, 'locker', 1, 1) == nil and #given == before)
peds[2] = fleeca.lockers[2]
advance(2000)
BR.Start(2, 'locker', 1, 2)
BR.Cancel(2)
check('cancelling frees the locker', BR.Public(1).lockers[2] == nil)
advance(2000)
rolls = { Config.BankTypes.fleeca.lockerTime[1], 0.01, 1 } -- time, weapon roll, which weapon
doStep(2, 'locker', 1, 2)
check('a weapon roll gives the bank type\'s weapon', gotItem(2, 'weapon_stungun') == 1)
peds[2] = fleeca.lockers[3]
advance(2000)
rolls = { Config.BankTypes.fleeca.lockerTime[1], 0.5, 1, 2, 2500, 3 } -- time, no weapon, tier 1, option 2 (bills), worth, 3 bags
doStep(2, 'locker', 1, 3)
local bags = 0
for _, g in ipairs(given) do if g.src == 2 and g.item == 'markedbills' then bags = bags + 1 check('each bag is worth what the server rolled', g.amount == 1 and g.info and g.info.worth >= 2300) end end
check('marked bills are given one bag per slot', bags == 3)

-- ── reset ──
advance(Config.BankTypes.fleeca.resetMinutes * 60000)
check('the bank closes again after its time', not BR.State(1).open and BR.Active() == nil and BR.Public(1).lockers[1] == nil)
check('and the scoreboard hook is told', busyFlags.bankrobbery == false)
advance(2000)
check('then another bank can be hit', BR.Start(4, 'hack', 2) ~= nil)
BR.Cancel(4)

-- ── failed hacks lock the panel ──
items[4] = { electronickit = 10, trojan_usb = 10 }
for _ = 1, Config.Hack.MaxFails do advance(2000) doStep(4, 'hack', 2, nil, false) end
advance(2000)
check('too many failed hacks lock the panel', BR.Start(4, 'hack', 2) == nil and lastNote(4).text == Lang:t('error.security_lock_active'))
advance(Config.Hack.LockoutMinutes * 60000)
check('until the lockout ends', BR.Start(4, 'hack', 2) ~= nil)
BR.Cancel(4)

-- ── Paleto: card, thermite gate, drilled lockers ──
local paleto = Config.Banks.paleto
join(5, paleto.card.coords)
advance(2000)
check('no card, no entry', BR.Start(5, 'card', 'paleto') == nil)
items[5] = { security_card_01 = 1 }
advance(2000)
doStep(5, 'card', 'paleto')
check('the card is used up and opens the vault', items[5].security_card_01 == 0 and BR.State('paleto').open)
check('the vault door is unlocked by the server in qb-doorlock', doors[#doors].id == paleto.card.doorId and doors[#doors].locked == false and doors[#doors].src == 5)
peds[5] = paleto.thermite[1].coords
advance(2000)
check('thermite needs thermite', BR.Start(5, 'gate', 'paleto', 1) == nil)
items[5].thermite = 2
advance(2000)
check('and a lighter', BR.Start(5, 'gate', 'paleto', 1) == nil and lastNote(5).text == Lang:t('error.missing_ignition_source'))
items[5].lighter = 1
advance(2000)
doStep(5, 'gate', 'paleto', 1, false)
check('a failed thermite burns out (used up), gate stays shut', items[5].thermite == 1 and not BR.State('paleto').gates[1])
check('the fire starts where the server says (the player), not where a client says', lastSent('vanta-bankrobbery:client:Fire').args[1] == peds[5])
advance(2000)
usable.thermite(5)
check('using thermite from the inventory at the gate starts the same step', lastSent('vanta-bankrobbery:client:Step', 5).args[1] == 'gate')
advance(Config.Thermite.Time)
BR.Finish(5, 'gate', true)
check('the gate burns open', BR.State('paleto').gates[1] == true and doors[#doors].id == paleto.thermite[1].doorId)
check('the fire is at the gate', lastSent('vanta-bankrobbery:client:Fire').args[1] == paleto.thermite[1].coords)
peds[5] = paleto.lockers[1]
advance(2000)
check('Paleto lockers need a drill', BR.Start(5, 'locker', 'paleto', 1) == nil and lastNote(5).text == Lang:t('error.safe_too_strong'))
items[5].drill = 1
advance(2000)
doStep(5, 'locker', 'paleto', 1)
check('with a drill (kept)', BR.Public('paleto').lockers[1] == 'open' and items[5].drill == 1)
advance(Config.BankTypes.paleto.resetMinutes * 60000)
check('Paleto resets and its doors lock again', not BR.State('paleto').open and doors[#doors].locked == true)

-- ── Pacific: card door first, then the vault hack ──
local pacific = Config.Banks.pacific
join(6, pacific.hack)
items[6] = { electronickit = 2, trojan_usb = 2, security_card_02 = 1 }
check('the Pacific vault cannot be hacked before the card door', BR.Start(6, 'hack', 'pacific') == nil and lastNote(6).text == Lang:t('error.door_first'))
peds[6] = pacific.card.coords
advance(2000)
doStep(6, 'card', 'pacific')
check('the card opens the outer door only', BR.State('pacific').cardUsed and not BR.State('pacific').open and BR.Active() == 'pacific')
peds[6] = pacific.hack
advance(2000)
doStep(6, 'hack', 'pacific', nil, true)
check('then the vault can be hacked', BR.State('pacific').open)
BR.Reset('pacific')
check('/resetbanks style reset clears Pacific', not BR.State('pacific').cardUsed and BR.Active() == nil)

-- ── power stations ──
join(7, Config.PowerStations[1])
advance(2000)
check('a station cannot be blown without thermite (qb-bankrobbery:server:SetStationStatus took any client\'s word)', BR.Start(7, 'station', nil, 1) == nil)
items[7] = { thermite = 20, lighter = 1 }
local function blow(i)
    peds[7] = Config.PowerStations[i]
    advance(2000)
    doStep(7, 'station', nil, i, true)
end
blow(1) blow(2)
check('blown stations are tracked by the server', BR.Station(1) and BR.Station(2) and not BR.Station(3))
check('blowing one from far away is refused', (function() peds[7] = vector3(0, 0, 0) advance(2000) return BR.Start(7, 'station', nil, 3) == nil end)())
blow(11)
check('stations 1, 2 and 11 silence Fleeca 1 and 2', BR.State(1).alarm == false and BR.State(2).alarm == false and BR.State(3).alarm == true)
check('and knock out police cameras', lastSent('police:client:SetCamera') ~= nil)
local alertsBefore = #alerts
items[1] = { electronickit = 1, trojan_usb = 1 }
peds[1] = fleeca.hack
advance(Config.AlertCooldown * 60000)
doStep(1, 'hack', 1, nil, true)
check('a silenced bank does not call the police', #alerts == alertsBefore and BR.State(1).open)
BR.Reset(1)
for i = 1, #Config.PowerStations do if not BR.Station(i) then blow(i) end end
check('every station down: a blackout through vanta-weathersync', blackoutCalls[#blackoutCalls] == true)
check('and every bank alarm is off', BR.State('pacific').alarm == false and BR.State(6).alarm == false)
advance(Config.BlackoutMinutes * 60000)
check('the power comes back after the blackout', blackoutCalls[#blackoutCalls] == false and not BR.Station(1) and BR.State(1).alarm == true)
check('StationsDown: groups', (function()
    blow(9) blow(10)
    return BR.StationsDown({ { 1, 2, 3 }, { 9, 10 } }) and not BR.StationsDown({ 9, 10, 11 }) and BR.StationsDown(9)
end)())

-- ── usable security cards only at their own reader ──
peds[5] = Config.Banks.pacific.card.coords
items[5].security_card_01 = 1
advance(2000)
usable.security_card_01(5)
check('a Paleto card does nothing at the Pacific reader', not BR.State('pacific').cardUsed and lastSent('vanta-bankrobbery:client:Step', 5).args[1] ~= 'card')

-- ── misc ──
check('a player leaving frees their locker', (function()
    peds[2] = fleeca2.lockers[1]
    items[4] = { electronickit = 1, trojan_usb = 1 }
    peds[4] = fleeca2.hack
    advance(Config.Hack.LockoutMinutes * 60000)
    doStep(4, 'hack', 2, nil, true)
    advance(2000)
    BR.Start(2, 'locker', 2, 1)
    _G.source = 2 handlers.playerDropped() _G.source = nil
    return BR.Public(2).lockers[1] == nil
end)())
check('unknown steps and banks are ignored', BR.Start(3, 'vault', 1) == nil and BR.Start(3, 'hack', 'nowhere') == nil)
check('/resetbanks is admin only', commands.resetbanks.perm == 'admin')
commands.resetbanks.fn(0, {})
check('/resetbanks closes everything', BR.Active() == nil and not BR.State(2).open)
local got
callbacks['vanta-bankrobbery:server:GetState'](3, function(list) got = list end)
check('clients get the public state of every bank', got and got.pacific and got[1] and got[1].lockers)
check('exports', _G.export_IsRobberyActive and _G.export_GetActiveBank)

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua', 'lib/client.lua', 'lib/spots.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do
        if key:sub(-1) ~= '.' then check('English has ' .. key, Lang:t(key) ~= key) end
    end
    for key in src:gmatch("'(general%.[%w_]+)'") do check('English has ' .. key, Lang:t(key) ~= key) end
end
for _, t in pairs(Config.BankTypes) do check('alert text for ' .. t.loot, Lang:t('alert.' .. t.loot, { bank = 'x' }) ~= 'alert.' .. t.loot) end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
