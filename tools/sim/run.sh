#!/bin/bash
# usage: run.sh ch n
for i in $(seq 1 $2); do timeout 300 google-chrome --headless --no-sandbox --user-data-dir=/tmp/sim/ud$1_$i --virtual-time-budget=3000000 --dump-dom "file:///tmp/sim/g$1.html" 2>/dev/null | grep -o 'data-log="[^"]*"' | sed 's/&gt;/>/g'; rm -rf /tmp/sim/ud$1_$i; done
