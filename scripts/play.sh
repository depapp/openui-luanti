#!/bin/sh
# Starts the bridge and opens Luanti in the OpenUI world.
# With THESYS_API_KEY set it asks the OpenUI Gateway; without it, it replays a bundled example.
set -e
cd "$(dirname "$0")/.."
mkdir -p run/world
GAMES="${LUANTI_USER_PATH:-$HOME/.minetest}/games"
mkdir -p "$GAMES"
[ -e "$GAMES/openui_world" ] || ln -s "$PWD/game" "$GAMES/openui_world"
[ -f run/luanti.conf ] || cp luanti.conf run/luanti.conf
[ -f run/world/world.mt ] || printf 'gameid = openui_world\nbackend = sqlite3\nmg_name = singlenode\n' > run/world/world.mt
[ -d bridge/node_modules ] || (cd bridge && npm install)
(cd bridge && exec node --import tsx server.ts) &
BRIDGE=$!
trap 'kill $BRIDGE' EXIT
luanti --go --gameid openui_world --config "$PWD/run/luanti.conf" --world "$PWD/run/world" --name builder
