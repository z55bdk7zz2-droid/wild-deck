# Wild Deck

An original animal card roguelite for iOS and Android. Scout the dog and the animals of four biomes (Boreal Forest, Savannah, Amazon Rainforest and Ocean) fight the machines and greedy corporations wrecking nature.

## Layout
- `web/`: the complete game as one HTML file (`index.html`) plus art (`art/`). Open `web/index.html` in a browser to play.
- `tools/cut-sprite.py`: cuts enemy sprites out of their white backgrounds.
- `tools/sim/`: a headless balance simulator (see its README).

## Adding art
- Cards: resize to 360px, save as `web/art/<card-id>.jpg` and add the id to the `ART` set.
- Enemies: shave 8px, run `tools/cut-sprite.py`, save as `web/art/sprites/<key>.png` and add the key to `SPRITES`.
