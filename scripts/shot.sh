#!/bin/sh
# Captures the Luanti window on display :0 into the given file.
W=$(DISPLAY=:0 wmctrl -l | awk '/Luanti 5/ {print $1; exit}')
[ -n "$W" ] || exit 1
for _ in 1 2 3 4 5; do
  DISPLAY=:0 import -window "$W" "$1" 2>/dev/null && [ -s "$1" ] && exit 0
  sleep 0.5
done
exit 1
