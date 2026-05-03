fx_version 'cerulean'
game 'gta5'

name 'qb_policeboss'
author 'Deevn '
description 'Police Boss Menu using interact system + custom notifications + attendance logging'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js'
}

shared_script 'config.lua'
client_script 'client.lua'
server_script {
    '@oxmysql/lib/MySQL.lua',
    'server.lua'
}

server_scripts {
    'server/utils/.mocks.js',
}
