#!/bin/bash
# usage: run.sh <tag> <n>   (plays n full runs of /tmp/sim/g<tag>.html, one result line per run)
for i in $(seq 1 $2); do timeout 600 google-chrome --headless --no-sandbox --user-data-dir=/tmp/sim/ud$1_$i --virtual-time-budget=20000000 --dump-dom "file:///tmp/sim/g$1.html" 2>/dev/null | grep -o 'data-log="[^"]*"' | sed 's/&gt;/>/g'; rm -rf /tmp/sim/ud$1_$i; done
