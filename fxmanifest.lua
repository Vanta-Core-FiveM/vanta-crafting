fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'vanta-crafting'
author 'Vanta Core (based on qb-crafting by Kakarot)'
description 'Workbenches for Vanta Core: recipes, materials, timing and crafting reputation all decided by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-crafting'

provide 'qb-crafting'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'config.lua',
}

server_script 'server/main.lua'
client_scripts {
    'lib/client.lua',
    'client/main.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/crafting.css',
    'html/app.js',
}

dependencies {
    'vanta-core',
    'vanta-inventory',
}
