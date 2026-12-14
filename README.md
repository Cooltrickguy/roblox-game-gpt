# Hearthfront

An original Roblox mining game. You dig into a glacier wall, haul ore home to a
warm crater town, and grow from a frozen camp into a thriving operation. Your
warmth runs down while you dig, so every trip is a choice: one more block, or
head home now.

- Design: [`docs/superpowers/specs/2026-12-11-hearthfront-design.md`](docs/superpowers/specs/2026-12-11-hearthfront-design.md)
- Current build plan: [`docs/superpowers/plans/2026-12-11-hearthfront-step1-the-loop.md`](docs/superpowers/plans/2026-12-11-hearthfront-step1-the-loop.md)
- Latest playtest checklist: [`docs/playtest/2026-12-14-loop-and-forge.md`](docs/playtest/2026-12-14-loop-and-forge.md)

## Who does what

- **Claude** writes all the code, runs the tests, and uploads each new version
  to the Roblox experience automatically.
- **The owner** makes the design calls, answers questions, and playtests at the
  checkpoints in the plan.
- **Don't edit the place in Studio.** Every upload replaces the whole place with
  what is in this repo, so changes made by hand in Studio are lost.

## How it fits together

| Folder | Becomes in the game | What lives there |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | `Config` (all tunable numbers), `Theme` (colours and sounds), `Remotes`, and `Logic/` |
| `src/shared/Logic` | `ReplicatedStorage.Shared.Logic` | Pure rules with no Roblox calls, so they can be tested outside Roblox |
| `src/server` | `ServerScriptService.Server` | `Main` starts the server; `Services/`, `World/`, `Dev/`, `Packages/` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | `Main` starts the client; `Controllers/` |
| `tests` | (not in the game) | Lune tests for `Config` and everything in `Logic/` |
| `tools/blender` | (not in the game) | Blender scripts for the character rig and animations, run headless (Blender 4.2 LTS) |

The server is the authority on everything that matters: blocks, ore, coins and
warmth. Clients only send "I hit this block" and draw what the server says.

## Commands (run by Claude)

```bash
lune run tests/run                                    # run every test
selene --allow-warnings src tests                     # lint (typos, undefined names)
rojo build default.project.json -o build/Hearthfront.rbxlx   # build the place file
scripts/upload.sh                                     # test, build, upload a new Saved version
```

Animation previews (Blender 4.2 LTS, headless):

```bash
blender -b -P tools/blender/swing_preview.py -- stills OUT   # key poses as images
blender -b -P tools/blender/swing_preview.py -- video OUT    # all frames (~25 min on 4 cores)
python3 tools/blender/make_video.py OUT preview.mp4          # stitch and label
```

`scripts/upload.sh` reads the experience and place IDs from `scripts/place.env`.
The Open Cloud API key is never stored in the repo: the cloud workspace's network
proxy adds it to requests for `apis.roblox.com`.

Tool versions: Rojo 7.7.1, Lune 0.11.2 and Selene 0.33.0 (pinned in `rokit.toml`).
Selene uses `roblox-lite.yml`, a short list of the Roblox globals the game uses.

## Testing in Studio

When the place runs in Studio, the server prints a `[SelfCheck]` report to the
Output window: one PASS or FAIL line per check, then a total. A Studio-only dev
panel adds buttons such as "Fill pack" and "Add coins" to make testing quick.
Neither exists in the live game.

## Third-party code

- [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) 1.0.3 by loleris
  (Apache-2.0), vendored in `src/server/Packages`. Licence in `third_party/ProfileStore/`.
