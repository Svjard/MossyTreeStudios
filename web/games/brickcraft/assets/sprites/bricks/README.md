# Breakout Blocks

Cel-shaded breakout bricks in 9 materials, 10 sizes and 5 damage states.

## Materials
wood, stone, clay, moss (mossy stone), iron_ore, coal, gold_ore, magma (lava veins), crystal (amethyst)

## Sizes (1x pixels, all on a 32px grid)
64x32, 96x32, 128x32, 128x64, 192x64, 256x64, 64x64, 128x128, 32x64, 64x128

Tall blocks (32x64, 64x128) have grain and cracks running vertically.

## Damage states (cumulative)
| Frame | State        | Adds                                    |
|-------|--------------|-----------------------------------------|
| 0     | intact       |                                         |
| 1     | cracked      | short crack from one end                |
| 2     | damaged      | that crack runs full length, branches   |
| 3     | broken       | second crack, bottom-right corner chip  |
| 4     | shattered    | third crack, top-left chip, edge bite   |

For blocks that take fewer hits, skip frames, e.g. 3 hits = 0, 2, 4; 2 hits = 0, 3.

## Files
- `<material>/<material>_<w>x<h>_<state>.png` plus `@2x` and `@4x`
- `<material>/<material>_atlas.png` / `@2x` with TexturePacker JSON-hash `.json` (loads in Phaser, PixiJS, and most engines)
- Pivot is the center; the collision box is the full frame.

## Regenerating
Requires Python 3 with numpy and Pillow.

```
python3 generate_blocks.py <output_dir> [material ...]
```

With no materials listed it renders all of them. Palettes, textures and crack styles are defined in the `MATS` table in the script; sizes are in `SIZES`. Each block uses a fixed seed, so output is reproducible; change the seed in `render_material` to get different variations.
