Balance simulator. A bot plays whole runs (all four chapters, deck carried over): it blocks when incoming damage beats its Block, otherwise attacks the weakest foe; it takes a random map path, picks the first reward (or one that fits its build), skips rewards once the deck has 24 cards, heals at campfires below 65% HP, otherwise upgrades, and picks "Train" at each chapter camp.
1. ./mk.sh ../../web/index.html new   -> /tmp/sim/gnew.html (index.html with drv.js injected). Put art next to it: ln -s <repo>/web/art /tmp/sim/art
2. node sim.js /tmp/sim/gnew.html 100 4 > /tmp/sim/res.txt   (Playwright fake clock, about 4 runs a minute per worker)
3. python3 agg.py /tmp/sim/res.txt   -> full-run wins, where runs ended, per-chapter HP loss and deaths by fight type, HP left after each boss.
Old run.sh (headless Chrome --virtual-time-budget) no longer advances timers in current Chrome; use sim.js.
Bot results before the 2026-12-09 rework (each chapter played fresh): Ch1 62%, Ch2 90%, Ch3 83%, Ch4 82%.
