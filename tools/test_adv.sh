#!/bin/bash
# Adventure mode: rules, and good and clumsy bots playing a stage to the end, side by side.
# test_adv.sh        all stages, one after the other      test_adv.sh 2    only stage 2
# test_adv.sh weapons   every fighter plays stage 2 with every weapon (also part of the full run)
cd "$(dirname "$0")/.."
G=tools/godot/Godot_v4.8-stable_win64_console.exe
timeout 40 $G --headless --path game --import 2>&1 | grep -E -A3 "SCRIPT ERROR|Parse Error"
r=0
for st in ${1:-1 2 3 weapons}; do
  T=$(mktemp -d)
  if [ "$st" = weapons ]; then set -- play:{nugget,fries,drumstick,wing,pop}:1:1:{fork,spatula,knives}
  else set -- rules play:{nugget,fries,drumstick,wing,pop}:{0,1}:$((st - 1)); fi
  for s in "$@"; do
    timeout 60 $G --headless --path game -s tests/test_adv.gd -- $s > "$T/${s//:/_}" 2>&1 &
  done
  wait
  cat "$T"/* | grep -vE "^Godot|^$|unref|Unref|Thread object|wait_to_finish|~Thread|RID alloc|Pages in use|~Paged|lands and ends"
  ok=$(grep -l "^ALL PASSED" "$T"/* | wc -l)
  if [ "$ok" = $# ] && ! grep -q "SCRIPT ERROR" "$T"/*; then echo "== stage $st: $#/$# sections passed"; else echo "== stage $st: FAILED ($ok/$#)"; r=1; fi
  rm -r "$T"
done
exit $r
