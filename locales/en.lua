local Translations = {
    success = {
        success_message = 'Successful',
        fuses_are_blown = 'The fuses have been blown',
        door_has_opened = 'The door has opened',
        vault_open = 'The vault is opening',
        banks_reset = 'Every bank and power station has been reset',
    },
    error = {
        cancel_message = 'Cancelled',
        safe_too_strong = 'Looks like the safe lock is too strong... (you need a drill)',
        missing_item = "You're missing an item...",
        bank_already_open = 'The bank is already open...',
        minimum_police_required = 'Minimum of %{police} police required',
        security_lock_active = 'The security lock is active, opening the door is currently not possible',
        fuses_already_blown = 'The fuses are already blown...',
        missing_ignition_source = "You're missing an ignition source",
        door_first = 'The outer security door is still locked',
        vault_closed = 'The vault is still closed',
        gate_open = 'This gate is already open',
        locker_empty = 'This locker has already been emptied',
        in_use = 'Someone is already working on this',
        hack_failed = 'The hack failed',
        thermite_failed = 'The thermite burnt out',
    },
    general = {
        breaking_open_safe = 'Breaking the safe open...',
        connecting_hacking_device = 'Connecting the hacking device...',
        validating_bankcard = 'Validating card...',
        placing_thermite = 'Placing the thermite...',
        hack_panel = 'Hack the security panel',
        swipe_card = 'Swipe a security card',
        place_thermite = 'Place thermite',
        blow_fuses = 'Blow the fuses',
        break_safe_open_option_target = 'Break safe open',
        skill_hack = 'Bypassing the security',
        skill_thermite = 'Igniting the thermite',
    },
    alert = {
        fleeca = 'Bank robbery attempt at %{bank}',
        paleto = 'Blaine County Savings bank robbery attempt',
        pacific = 'Pacific Standard Bank robbery attempt',
    },
    progress = {
        cancel_hint = '[X] cancel',
    },
    commands = {
        resetbanks = 'Reset every bank and power station (admin)',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true,
})
