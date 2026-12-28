#!/bin/bash
# bash art/build_all.sh [names...]   builds several fighters side by side
cd "$(dirname "$0")"
for n in ${@:-nugget fries drumstick wing pop}; do (bash build.sh $n 2>&1 | sed "s/^/[$n] /") & done
wait
