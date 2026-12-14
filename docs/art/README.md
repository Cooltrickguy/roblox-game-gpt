# Art direction

Style: stylized low-poly "frosted diorama", **leaning cosy and warm** (design
spec §9). Firelight is the hero; the cold is soft and frames the warmth.
Saved in ForgeGUI as the style **Hearthfront — Frosted Diorama**:

- v1: first brief (cooler, more contrast)
- v2: cosier and warmer, chosen by the owner
- v3: v2 plus the two `v2-cosy` images as reference images (current)

| File | What it shows |
|---|---|
| `concept-town-v2-cosy.png` | **Current.** The crater town at dusk: Great Hearth, log cabins, lantern strings, a camp stove at each claim |
| `concept-tunnel-v2-cosy.png` | **Current.** A miner in a claim tunnel with a cracking block, ore in the walls, the camp stove behind |
| `concept-town-v1.png` | First pass at the town (cooler) |
| `concept-tunnel-v1.png` | First pass at a tunnel (cooler) |

These are concept images for mood and colour, not in-game screenshots. In-game
tunnels are square, one block at a time.

## Animation previews

| File | What it shows |
|---|---|
| `pickaxe-swing-preview-v1.mp4` | First pickaxe swing: 4 swings at game speed (0.25 s each) from the player's camera, one swing in slow motion, then game speed from the side. Made with `tools/blender/` |
| `pickaxe-swing-preview-v2.mp4` | The owner's changes: slower swings (0.375 s, about 2.7 a second, with more damage per hit) and chips only (no block squash or screen shake). Same three views as v1 |

The blocky miner is a stand-in to animate on; players use their own R15 avatars.
Effects in the preview (ice chips on every hit, a bigger spray when the block
breaks) are built in code, not in the animation.
