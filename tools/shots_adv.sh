#!/bin/bash
# Screenshot tours of adventure mode: the road to the boss, and the boss, side by side.
cd "$(dirname "$0")/.."
G=tools/godot/Godot_v4.8-stable_win64_console.exe
e=$(timeout 40 $G --headless --path game --import 2>&1 | grep -E -A3 "SCRIPT ERROR|Parse Error")
[ -n "$e" ] && { echo "$e"; exit 1; }
run() { timeout 85 $G --path game --position 5000,300 -- --capture "$@" 2>&1 | grep -vE "^$|^Godot|^Vulkan|unref|Unref|RID alloc|Pages in use|~Paged" | head -20; }
for t in ${@:-adv advbag advboss advcast adv2 adv2boss adv3 adv3boss}; do run ${t/:/ } & done; wait
