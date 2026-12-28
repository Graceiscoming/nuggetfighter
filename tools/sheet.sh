#!/bin/bash
# Every pose of every fighter on contact sheets (saved in the game's user folder, cap/sheet0-4.jpg).
cd "$(dirname "$0")/.."
G=tools/godot/Godot_v4.8-stable_win64_console.exe
e=$(timeout 60 $G --headless --path game --import 2>&1 | grep -E -A1 "SCRIPT ERROR|Parse Error")
[ -n "$e" ] && { echo "$e"; exit 1; }
run() { timeout 55 $G --path game --position 5000,500 -- --capture "$@" 2>&1 | grep -vE "unref|BUG: Unref|^$|^Godot|^Vulkan" | head -20; }
run sheet & run sheet second & run sheet third & run new & wait
