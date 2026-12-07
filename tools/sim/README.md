Balance simulator. A bot plays with a simple policy: it blocks when incoming damage beats its Block, otherwise it attacks the weakest foe. It takes a random map path and picks the first reward.
1. Build g<ch>.html: index.html with drv.js injected before </body>, and "location.hash.slice(1)||1" replaced with the chapter number. Copy art/ next to it.
2. ./run.sh <ch> <runs> > res<ch>.txt (headless Chrome, about 1 s per run). Run chapters in parallel, but never the same chapter twice at once (user-data-dir clash).
3. python3 agg.py prints the bot win rate and the average HP lost per battle, elite and boss for each chapter.
Bot win rates after the 2026-12-07 tuning: Ch1 62%, Ch2 90%, Ch3 83%, Ch4 82%. A human does better than the bot.
