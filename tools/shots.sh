#!/bin/bash
# Screenshot tour of the real game: training and a full match, side by side, plus the key bar.
cd "$(dirname "$0")/.."
G=tools/godot/Godot_v4.8-stable_win64_console.exe
e=$(timeout 40 $G --headless --path game --import 2>&1 | grep -E -A1 "SCRIPT ERROR|Parse Error")
[ -n "$e" ] && { echo "$e"; exit 1; }
timeout 55 $G --path game --position 5000,60 -- --capture > /tmp/cap1.log 2>&1 &
timeout 80 $G --path game --position 5000,300 -- --capture match > /tmp/cap2.log 2>&1 &
timeout 40 $G --path game --position 5000,500 -- --capture keys > /tmp/cap3.log 2>&1 &
wait
cat /tmp/cap1.log /tmp/cap2.log /tmp/cap3.log | grep -vE "^$|^Godot|^Vulkan" | head -${1:-30}
