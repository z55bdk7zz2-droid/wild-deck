#!/bin/bash
# usage: mk.sh <src.html> <tag>  -> /tmp/sim/g<tag>.html with the bot injected
python3 -c "
import sys;drv=open('$(dirname $0)/drv.js').read();s=open('$1').read().replace('</body>',drv+'</body>');open('/tmp/sim/g$2.html','w').write(s)"
