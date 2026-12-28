#!/bin/bash
# bash art/build.sh nugget   -> art/models/nugget.glb and art/renders/nugget_*.png
cd "$(dirname "$0")"
B=../tools/blender/blender-5.2.6-windows-x64/blender.exe
"$B" -b --python-exit-code 1 -P scripts/$1.py -- models/$1.glb 2>&1 | grep -E "Error|error|File |EXPORTED|line " 
for v in turnaround pose faces; do
  "$B" -b --python-exit-code 1 -P scripts/preview.py -- models/$1.glb "$PWD/renders/$1" $v 2>&1 | grep -E "Error|File |line |MORPHS|RENDERED" &
done
wait
