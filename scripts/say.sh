#!/bin/sh
# Types a chat line (or /command) into the Luanti window on display :0.
export DISPLAY=:0
W=$(wmctrl -l | awk '/Luanti 5/ {print $1; exit}')
xdotool windowactivate --sync "$W"
case "$1" in /*) xdotool key slash; T="${1#/}";; *) xdotool key t; T="$1";; esac
sleep 0.3
xdotool type --delay 12 "$T"
xdotool key Return
