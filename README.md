# vanta-bankrobbery

Bank robberies and power station sabotage for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core).
Forked from qb-bankrobbery.

- **Fleeca banks (6):** hack the vault panel with an `electronickit` and a `trojan_usb` (a Vanta skill check),
  then break the safety deposit lockers open.
- **Blaine County Savings (Paleto):** swipe a `security_card_01` to open the vault, burn the inner gate with
  `thermite`, and drill the lockers (`drill`).
- **Pacific Standard:** swipe a `security_card_02` at the upstairs door, hack the vault panel downstairs, burn two
  gates with thermite and drill the lockers.
- **Lockers** hold gold chains, watches, gold bars, marked bills, security cards for the next bank, crypto sticks
  or the odd weapon, rolled by the server from `Config.Loot`.
- **Power stations (13):** thermite on a fuse box knocks out police cameras and some Fleeca alarms
  (`Config.CameraHits`); all of them at once blacks out the city (vanta-weathersync) and silences every bank alarm.
- **Alarms** alert the police (vanta-policejob) with the bank's position, unless they were knocked out.
- Vault doors swing open for everyone when the server opens them and close again when the bank resets. Only one
  bank can be robbed at a time; it resets after 30 (Fleeca) or 90 minutes (Paleto, Pacific).
- `/resetbanks` (admin) closes every bank and repairs every power station.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core)
- [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory)
- Optional: [vanta-target](https://github.com/Vanta-Core-FiveM/vanta-target) (the default; `[E]` prompts without
  it), vanta-policejob (alerts, cameras, fingerprints), vanta-weathersync (blackout), vanta-hud (stress), and
  qb-doorlock / vanta-doorlock for the card doors and thermite gates (door ids 1-5 in `config.lua`).

## Installation

Put this folder in your `resources` directory and add, after `vanta-core` and `vanta-inventory`:

```cfg
ensure vanta-bankrobbery
```

It also answers to the `qb-bankrobbery` name. Settings are in `config.lua`: police needed per bank type, reset
times, step times and skill check difficulty, loot, power stations and the server hooks (`Config.Hooks`) for doors,
cameras, the scoreboard and the blackout.

Everything starts at the spot itself (vanta-target or `[E]`). Thermite and the security cards can also be used
from the inventory while standing at the gate, fuse box or card reader. The `electronickit` is not registered as
a usable item here (vanta-prison uses it for its gates); hack the panel from its prompt.

### For other resources

```lua
exports['vanta-bankrobbery']:IsRobberyActive() -- true while a bank is open
exports['vanta-bankrobbery']:GetActiveBank()   -- its id (1-6, 'paleto' or 'pacific') or nil
```

Door scripts other than qb-doorlock can listen for `AddEventHandler('vanta-bankrobbery:server:Door', function(doorId, locked, src) end)`.

## Security

The server owns every bank's state: vaults, card doors, gates, lockers (and who is working on one), the power
stations, the alarms and the one-bank-at-a-time lock. A client only asks to start a step at a spot and says when
it's done (and whether the skill check was passed). For every step the server checks:

- the police on duty (`Core.Functions.GetDutyCount('police')`) against the bank type's minimum;
- that the player stands at that exact panel, reader, gate, locker or fuse box, at the start and at the finish;
- the items (`electronickit` + `trojan_usb`, the right security card, `thermite` + `lighter`, `drill`) and takes the
  used-up ones itself;
- the time: it picks the duration and refuses a finish that comes early; one step at a time per player;
- the state: the vault must be open for gates and lockers, Pacific's door before its vault, each locker once,
  one player per locker, three failed hacks lock the panel for 20 minutes;
- the loot, rolled from `Config.Loot`, and the police alert, sent with the bank's own position.

The skill check itself runs on the client.

### Changes from qb-bankrobbery

- **Anyone could loot lockers without limit:** `qb-bankrobbery:server:recieveItem` paid out a locker's loot to any
  client standing next to it, as often as it was sent, whether or not the vault was open or the locker already
  emptied, and with no time taken.
- **Anyone could open a vault without items or a hack:** `qb-bankrobbery:server:setBankState` only checked the
  distance, so a client next to the panel opened the vault without a kit, card, hack or police on duty. Items
  were taken by separate events (`removeElectronicKit`, `removeBankCard`) that a cheat simply didn't send.
- **Anyone could change locker state:** `setLockerState` let a client mark any locker open or busy.
- **Anyone could blow power stations remotely:** `qb-bankrobbery:server:SetStationStatus` set any station hit (or
  repaired) from anywhere, turning off cameras and bank alarms and triggering city-wide blackouts.
- **Anyone could spawn fires** near the banks and stations at any coordinates (`thermite:StartServerFire`), and put
  out all fires on the server (`thermite:StopFires`).
- **Police calls were sent by the robber's client** (`qb-bankrobbery:server:callCops`), so a cheat just didn't
  send them; the police count, the "bank already open" and alarm checks were all on the client.
- Thermite gates were opened by the client calling qb-doorlock directly, without the server knowing anything had
  happened; and near Paleto every client sent a qb-doorlock update every second.
- The big banks' reset closed Paleto and Pacific together whichever was robbed, thermite gates were never locked
  again, and power stations were never repaired: after one blackout the alarms stayed on and stations stayed "hit"
  until a restart. Stations now repair after `Config.StationResetMinutes` (or when the blackout ends).
- Pacific's loot tiers had gaps (a roll of 10-24 gave the best tier) and its weapon chance was nearly zero
  (`~= or ~=`); every bank's loot now comes from one readable table.
- The whole server config (and its lockers' states) was sent to any client that asked (`GetConfig`); clients
  now only get each bank's public state.
- Replaced: PolyZone, qb-minigames' hacking game, the jQuery / Font Awesome thermite game (loaded from CDNs) and
  the `progressbar` resource, with Vanta prompts, a timer and the Vanta skill check. Non-English locales were dropped
  (the texts changed); English is complete.

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives (94 checks: the old vault, locker, station and fire holes, police counts,
distances, items, timing, one bank at a time, resets, failed-hack lockouts, Paleto and Pacific's card doors,
thermite gates and drills, loot rolls, power stations, cameras, alarms and the blackout, usable items, the admin
command and every text key).

## Credits

Based on qb-bankrobbery by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-bankrobbery (see LICENSE).
