#!/bin/bash
# Exports build/NuggetFighter.exe
cd "$(dirname "$0")/.."
mkdir -p build
timeout 100 tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path game --export-release Windows ../build/NuggetFighter.exe 2>&1 | grep -E "ERROR|WARN|rror:" | grep -v "BUG: Unref"
ls -la build
