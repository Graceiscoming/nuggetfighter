#!/bin/bash
# Adventure mode: rules, and good and clumsy bots playing a stage to the end, side by side.
# test_adv.sh        all stages, one after the other      test_adv.sh 2    only stage 2
cd "$(dirname "$0")/.."
G=tools/godot/Godot_v4.8-stable_win64_console.exe
timeout 40 $G --headless --path game --import 2>&1 | grep -E -A3 "SCRIPT ERROR|Parse Error"
r=0
for st in ${1:-1 2 3}; do
  T=$(mktemp -d)
  for s in rules play:{nugget,fries,drumstick,wing}:{0,1}:$((st - 1)); do
    timeout 60 $G --headless --path game -s tests/test_adv.gd -- $s > "$T/${s//:/_}" 2>&1 &
  done
  wait
  cat "$T"/* | grep -vE "^Godot|^$|unref|Unref|Thread object|wait_to_finish|~Thread|RID alloc|Pages in use|~Paged|lands and ends"
  ok=$(grep -l "^ALL PASSED" "$T"/* | wc -l)
  if [ "$ok" = 9 ] && ! grep -q "SCRIPT ERROR" "$T"/*; then echo "== stage $st: 9/9 sections passed"; else echo "== stage $st: FAILED ($ok/9)"; r=1; fi
  rm -r "$T"
done
exit $r
