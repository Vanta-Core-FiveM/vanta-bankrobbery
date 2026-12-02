fx_version 'cerulean'
game 'gta5'
lua54 'yes'
use_fxv2_oal 'yes'
name 'vanta-bankrobbery'
author 'Vanta Core (based on qb-bankrobbery by Kakarot)'
description 'Bank robberies and power stations for Vanta Core: every vault, locker, gate and reward decided by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-bankrobbery'

-- Resources that look for qb-bankrobbery keep working.
provide 'qb-bankrobbery'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'config.lua',
}

-- No PolyZone, qb-minigames, progressbar or jQuery: lib/ has the prompts, the timer and the skill check.
client_scripts {
    'lib/client.lua',
    'lib/spots.lua',
    'client/main.lua',
}

server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/skill.css',
    'html/app.js',
}

dependency 'vanta-core'
