Config = {}

-- vanta-target interactions by default; [E] prompts when target is off (setr UseTarget false) or missing
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing'

Config.PoliceJob = 'police'
-- Sent on the server as TriggerEvent(Config.PoliceAlertEvent, source, message, coords); vanta-policejob listens.
Config.PoliceAlertEvent = 'vanta-policejob:server:Alert'
Config.AlertCooldown = 5          -- minutes before the same bank's alarm calls the police again

Config.Distance = 2.0             -- how close (metres) you must be to a panel, card reader, gate or locker
Config.UsableItems = true         -- security cards and thermite can also be used from the inventory at the spot

-- ── Bank types ─────────────────────────────────────────────────────────────
-- police: officers on duty needed to start anything at the bank (and to open its lockers)
-- resetMinutes: how long the bank stays open (and every other bank stays locked) once it is hit
-- drill: lockers need a `drill` (not used up); lockerTime: ms to open one (picked by the server)
-- loot: the table in Config.Loot
Config.BankTypes = {
    fleeca = { police = 2, resetMinutes = 30, drill = false, lockerTime = { 27000, 37000 }, loot = 'fleeca' },
    paleto = { police = 3, resetMinutes = 90, drill = true, lockerTime = { 18000, 30000 }, loot = 'paleto' },
    pacific = { police = 4, resetMinutes = 90, drill = true, lockerTime = { 18000, 30000 }, loot = 'pacific' },
}

-- ── Steps ──────────────────────────────────────────────────────────────────
-- Hacking a vault panel: needs an electronickit and a trojan_usb (both used up, whether it works or not)
Config.Hack = {
    Items = { 'electronickit', 'trojan_usb' },
    Time = { 5000, 10000 },       -- ms connecting the device, then the skill check
    Difficulty = 'hard',
    MaxFails = 3,                 -- failed hacks before the bank's panel locks...
    LockoutMinutes = 20,          -- ...for this long
}

-- Swiping a security card (the card is used up)
Config.Card = { Time = { 5000, 10000 } }

-- Thermite on a gate or a power station fuse box: needs thermite (used up) and a lighter
Config.Thermite = {
    Item = 'thermite',
    Ignition = 'lighter',
    Time = 4000,                  -- ms placing the charge, then the skill check
    Difficulty = 'hard',
    Police = 2,                   -- officers on duty needed to use thermite
    FireTime = { 10000, 15000 },  -- ms the fire burns
}

Config.LockerStress = { 4, 8 }    -- stress gained per locker (vanta-hud)
Config.EvidenceChance = 65        -- % chance to leave a fingerprint when working without gloves

-- ── Banks ──────────────────────────────────────────────────────────────────
-- hack: the vault panel (hacking it opens the vault)
-- card: a card reader { coords, item, doorId, opensVault }. doorId is a door in qb-doorlock / vanta-doorlock
--       that the server unlocks. With opensVault = false the card only opens that door, and the vault panel
--       can only be hacked after it (Pacific).
-- thermite: gates burnt open once the vault is open ({ coords, doorId })
-- vault/object/heading: where the vault door is, its model and its closed/open heading
Config.Banks = {
    [1] = {
        label = 'Fleeca Alta',
        type = 'fleeca',
        hack = vector3(311.15, -284.49, 54.16),
        vault = vector3(311.15, -284.49, 54.16),
        object = `v_ilev_gb_vauldr`,
        heading = { closed = 250.0, open = 160.0 },
        camId = 21,
        lockers = {
            vector3(311.16, -287.71, 54.14),
            vector3(311.86, -286.21, 54.14),
            vector3(313.39, -289.15, 54.14),
            vector3(311.7, -288.45, 54.14),
            vector3(314.23, -288.77, 54.14),
            vector3(314.83, -287.33, 54.14),
            vector3(315.24, -284.85, 54.14),
            vector3(314.08, -283.38, 54.14),
        },
    },
    [2] = {
        label = 'Fleeca Legion Square',
        type = 'fleeca',
        hack = vector3(146.92, -1046.11, 29.36),
        vault = vector3(146.92, -1046.11, 29.36),
        object = `v_ilev_gb_vauldr`,
        heading = { closed = 250.0, open = 160.0 },
        camId = 22,
        lockers = {
            vector3(149.84, -1044.9, 29.34),
            vector3(151.16, -1046.64, 29.34),
            vector3(147.16, -1047.72, 29.34),
            vector3(146.54, -1049.28, 29.34),
            vector3(146.88, -1050.33, 29.34),
            vector3(150.0, -1050.67, 29.34),
            vector3(149.47, -1051.28, 29.34),
            vector3(150.58, -1049.09, 29.34),
        },
    },
    [3] = {
        label = 'Fleeca Hawick Ave',
        type = 'fleeca',
        hack = vector3(-353.82, -55.37, 49.03),
        vault = vector3(-353.82, -55.37, 49.03),
        object = `v_ilev_gb_vauldr`,
        heading = { closed = 250.0, open = 160.0 },
        camId = 23,
        lockers = {
            vector3(-350.99, -54.13, 49.01),
            vector3(-349.53, -55.77, 49.01),
            vector3(-353.54, -56.94, 49.01),
            vector3(-354.09, -58.55, 49.01),
            vector3(-353.81, -59.48, 49.01),
            vector3(-349.8, -58.3, 49.01),
            vector3(-351.14, -60.37, 49.01),
            vector3(-350.4, -59.92, 49.01),
        },
    },
    [4] = {
        label = 'Fleeca Del Perro Blvd',
        type = 'fleeca',
        hack = vector3(-1210.77, -336.57, 37.78),
        vault = vector3(-1210.77, -336.57, 37.78),
        object = `v_ilev_gb_vauldr`,
        heading = { closed = 296.863, open = 206.863 },
        camId = 24,
        lockers = {
            vector3(-1209.68, -333.65, 37.75),
            vector3(-1207.46, -333.77, 37.75),
            vector3(-1209.45, -337.47, 37.75),
            vector3(-1208.65, -339.06, 37.75),
            vector3(-1207.75, -339.42, 37.75),
            vector3(-1205.28, -338.14, 37.75),
            vector3(-1205.08, -337.28, 37.75),
            vector3(-1205.92, -335.75, 37.75),
        },
    },
    [5] = {
        label = 'Fleeca Great Ocean Hwy',
        type = 'fleeca',
        hack = vector3(-2956.55, 481.74, 15.69),
        vault = vector3(-2956.55, 481.74, 15.69),
        object = `hei_prop_heist_sec_door`,
        heading = { closed = 357.542, open = 267.542 },
        camId = 25,
        lockers = {
            vector3(-2958.54, 484.1, 15.67),
            vector3(-2957.3, 485.95, 15.67),
            vector3(-2955.09, 482.43, 15.67),
            vector3(-2953.26, 482.42, 15.67),
            vector3(-2952.63, 483.09, 15.67),
            vector3(-2952.45, 485.66, 15.67),
            vector3(-2953.13, 486.26, 15.67),
            vector3(-2954.98, 486.37, 15.67),
        },
    },
    [6] = {
        label = 'Fleeca Route 68',
        type = 'fleeca',
        hack = vector3(1175.96, 2712.87, 38.09),
        vault = vector3(1175.96, 2712.87, 38.09),
        object = `v_ilev_gb_vauldr`,
        heading = { closed = -270.542, open = -370.542 },
        camId = 25,
        lockers = {
            vector3(1173.69, 2710.76, 38.07),
            vector3(1171.78, 2711.94, 38.07),
            vector3(1175.25, 2714.51, 38.07),
            vector3(1175.26, 2715.97, 38.07),
            vector3(1174.27, 2716.83, 38.07),
            vector3(1172.32, 2716.82, 38.07),
            vector3(1171.25, 2716.08, 38.07),
            vector3(1171.23, 2714.44, 38.07),
        },
    },
    paleto = {
        label = 'Blaine County Savings Bank',
        type = 'paleto',
        card = { coords = vector3(-105.61, 6472.03, 31.62), item = 'security_card_01', doorId = 4, opensVault = true },
        vault = vector3(-105.61, 6472.03, 31.62),
        object = -1185205679,
        heading = { closed = 45.45, open = 130.45 },
        camId = 26,
        thermite = {
            { coords = vector3(-106.11, 6475.36, 31.62), doorId = 5 },
        },
        lockers = {
            vector3(-107.4, 6473.87, 31.62),
            vector3(-107.66, 6475.61, 31.62),
            vector3(-103.52, 6475.03, 31.62),
            vector3(-102.3, 6476.13, 31.66),
            vector3(-102.43, 6477.45, 31.67),
            vector3(-103.97, 6478.97, 31.62),
            vector3(-105.39, 6479.19, 31.67),
            vector3(-106.57, 6478.01, 31.62),
        },
    },
    pacific = {
        label = 'Pacific Standard',
        type = 'pacific',
        card = { coords = vector3(261.95, 223.11, 106.28), item = 'security_card_02', doorId = 1, opensVault = false },
        hack = vector3(253.25, 228.44, 101.68),
        vault = vector3(253.25, 228.44, 101.68),
        vaultSearch = 20.0,
        object = 961976194,
        heading = { closed = 160.00001, open = 70.00001 },
        camId = 26,
        thermite = {
            { coords = vector3(252.55, 221.15, 101.68), doorId = 2 },
            { coords = vector3(261.15, 215.21, 101.68), doorId = 3 },
        },
        lockers = {
            vector3(258.57, 218.36, 101.68),
            vector3(260.82, 217.62, 101.68),
            vector3(259.33, 213.76, 101.68),
            vector3(257.09, 214.55, 101.68),
            vector3(263.7, 216.48, 101.68),
            vector3(265.81, 215.81, 101.68),
            vector3(266.43, 214.37, 101.68),
            vector3(265.71, 212.49, 101.68),
            vector3(264.24, 211.92, 101.68),
            vector3(262.21, 212.67, 101.68),
        },
    },
}

-- ── Locker loot (rolled by the server) ─────────────────────────────────────
-- weaponChance: % chance the locker holds one of `weapons` instead.
-- tiers: a roll of 1-100 picks the first tier with upTo >= roll, then one of its options at random; every
-- item in that option is given. worth = each bag of marked bills' value, crypto = a crypto stick's value.
local function bills(min, max, worthMin, worthMax)
    return { item = 'markedbills', min = min, max = max, worth = { worthMin, worthMax } }
end

Config.Loot = {
    fleeca = {
        weaponChance = 2,
        weapons = { 'weapon_stungun' },
        tiers = {
            { upTo = 49, options = { { { item = 'goldchain', min = 5, max = 15 } }, { bills(2, 3, 2300, 3200) } } },
            { upTo = 79, options = { { { item = 'rolex', min = 5, max = 15 } }, { bills(2, 3, 2300, 3200) } } },
            { upTo = 94, options = { { { item = 'goldbar', min = 1, max = 2 } }, { bills(2, 3, 2300, 3200) } } },
            { upTo = 100, options = { { { item = 'security_card_01', min = 1, max = 1 } } } },
        },
    },
    paleto = {
        weaponChance = 10,
        weapons = { 'weapon_vintagepistol' },
        tiers = {
            { upTo = 24, options = { { { item = 'goldchain', min = 10, max = 20 } }, { bills(1, 4, 4000, 6000) } } },
            { upTo = 69, options = { { { item = 'rolex', min = 10, max = 20 } }, { bills(1, 4, 4000, 6000) } } },
            { upTo = 94, options = { { { item = 'goldbar', min = 2, max = 4 } }, { bills(1, 4, 4000, 6000) } } },
            { upTo = 100, options = { { { item = 'security_card_02', min = 1, max = 1 } } } },
        },
    },
    pacific = {
        weaponChance = 2,
        weapons = { 'weapon_microsmg', 'weapon_minismg' },
        tiers = {
            { upTo = 94, options = { { { item = 'goldbar', min = 4, max = 8 } }, { bills(1, 4, 19000, 21000) } } },
            { upTo = 100, options = { { bills(1, 4, 19000, 21000), { item = 'cryptostick', min = 1, max = 1, crypto = { 1, 3 } } } } },
        },
    },
}

-- ── Power stations ─────────────────────────────────────────────────────────
-- Thermite on a fuse box knocks out police cameras and Fleeca alarms (Config.CameraHits); every station at
-- once (HitsNeeded) blacks out the city for BlackoutMinutes and silences every bank alarm.
Config.HitsNeeded = 13
Config.BlackoutMinutes = 10
Config.StationResetMinutes = 60   -- the stations are repaired this long after the last one was hit

Config.PowerStations = {
    vector3(2835.24, 1505.68, 24.72),
    vector3(2811.76, 1500.6, 24.72),
    vector3(2137.73, 1949.62, 93.78),
    vector3(708.92, 117.49, 80.95),
    vector3(670.23, 128.14, 80.95),
    vector3(692.17, 160.28, 80.94),
    vector3(2459.16, 1460.94, 36.2),
    vector3(2280.45, 2964.83, 46.75),
    vector3(2059.68, 3683.8, 34.58),
    vector3(2589.5, 5057.38, 44.91),
    vector3(1343.61, 6388.13, 33.4),
    vector3(236.61, 6406.1, 31.83),
    vector3(-293.1, 6023.54, 31.54),
}

-- [police camera id (for type 'bank' also the Fleeca bank id)] = which stations must be down. A number is one
-- station, a list means all of them, a list of lists means every station of any one group.
Config.CameraHits = {
    [1] = { type = { 'police', 'bank' }, stationsToHitPolice = { 1, 2, 3, 4, 5, 6 }, stationsToHitBank = { 1, 2, 11 } },
    [2] = { type = { 'police', 'bank' }, stationsToHitPolice = { 1, 2, 3, 4, 5, 6 }, stationsToHitBank = { 1, 2, 11 } },
    [3] = { type = { 'police', 'bank' }, stationsToHitPolice = { 1, 2, 3, 4, 5, 6 }, stationsToHitBank = { 4, 5, 6, 8 } },
    [4] = { type = { 'police', 'bank' }, stationsToHitPolice = { 4, 5, 6 }, stationsToHitBank = { 12, 13 } },
    [5] = { type = { 'police', 'bank' }, stationsToHitPolice = { 4, 5, 6 }, stationsToHitBank = { 12, 13 } },
    [6] = { type = 'police', stationsToHitPolice = { 4, 5, 6 } },
    [7] = { type = 'police', stationsToHitPolice = 3 },
    [8] = { type = 'police', stationsToHitPolice = { 4, 5, 6 } },
    [9] = { type = 'police', stationsToHitPolice = { 7, 8 } },
    [10] = { type = 'police', stationsToHitPolice = { 7, 8 } },
    [11] = { type = 'police', stationsToHitPolice = 9 },
    [12] = { type = 'police', stationsToHitPolice = 9 },
    [13] = { type = 'police', stationsToHitPolice = 9 },
    [14] = { type = 'police', stationsToHitPolice = { 9, 10 } },
    [15] = { type = 'police', stationsToHitPolice = { 7, 9, 10 } },
    [16] = { type = 'police', stationsToHitPolice = { 7, 9, 10 } },
    [17] = { type = 'police', stationsToHitPolice = { 9, 10 } },
    [18] = { type = 'police', stationsToHitPolice = 3 },
    [19] = { type = 'police', stationsToHitPolice = { { 1, 2, 3 }, { 9, 10 } } },
    [20] = { type = 'police', stationsToHitPolice = 10 },
    [21] = { type = 'police', stationsToHitPolice = { 1, 2, 11 } },
    [22] = { type = 'police', stationsToHitPolice = { 1, 2, 11 } },
    [23] = { type = 'police', stationsToHitPolice = { 4, 5, 6, 8 } },
    [24] = { type = 'police', stationsToHitPolice = { 12, 13 } },
    [25] = { type = 'police', stationsToHitPolice = { 12, 13 } },
}

-- ── Server hooks (only called on the server) ───────────────────────────────
Config.Hooks = {}

--- Police cameras knocked out by power stations (vanta-policejob's camera ids)
function Config.Hooks.OnPoliceCameraHit(cameraIds)
    TriggerClientEvent('police:client:SetCamera', -1, cameraIds, false)
end

--- A bank was hit (its vault opened, or Pacific's card door)
function Config.Hooks.OnRobberyStart(bankId)
    TriggerEvent('qb-scoreboard:server:SetActivityBusy', type(bankId) == 'number' and 'bankrobbery' or bankId, true)
end

--- A bank reset (closed again)
function Config.Hooks.OnRobberyEnd(bankId)
    TriggerEvent('qb-scoreboard:server:SetActivityBusy', type(bankId) == 'number' and 'bankrobbery' or bankId, false)
end

--- A city-wide blackout started or ended
function Config.Hooks.OnBlackout(isBlackout)
    TriggerClientEvent(isBlackout and 'police:client:DisableAllCameras' or 'police:client:EnableAllCameras', -1)
end

--- Opens or locks a door in a door script. src is the robber (qb-doorlock wants a player to act as).
function Config.Hooks.SetDoor(doorId, locked, src)
    TriggerEvent('vanta-bankrobbery:server:Door', doorId, locked, src) -- for custom door scripts
    if not src then return end
    if GetResourceState('vanta-doorlock') == 'started' or GetResourceState('qb-doorlock') == 'started' then
        -- qb-doorlock's update sent from the server: (door, locked, src, usedLockpick, unlockAnyway,
        -- enableSounds, enableAnimation, sentSource)
        TriggerEvent('qb-doorlock:server:updateState', doorId, locked, false, false, true, true, false, src)
    end
end
