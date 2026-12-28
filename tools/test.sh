#!/bin/bash
# Runs the fight tests in parallel, one process per section.
cd "$(dirname "$0")/.."
G=tools/godot/Godot_v4.8-stable_win64_console.exe
T=$(mktemp -d)
for s in routes defence levels {fights,mash}:{nugget,fries,drumstick,wing,pop}; do
  timeout 90 $G --headless --path game -s tests/test_sim.gd -- $s > "$T/${s/:/_}" 2>&1 &
done
wait
cat "$T"/* | grep -vE "^Godot|^$"
ok=$(grep -l "^ALL PASSED" "$T"/* | wc -l)
if [ "$ok" = 13 ] && ! grep -q "SCRIPT ERROR" "$T"/*; then echo "== 13/13 sections passed"; r=0; else echo "== FAILED ($ok/13 sections passed)"; r=1; fi
rm -r "$T"
exit $r
