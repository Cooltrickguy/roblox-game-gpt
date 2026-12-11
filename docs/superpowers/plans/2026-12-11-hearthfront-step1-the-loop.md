# Hearthfront — Build Step 1 ("The Loop") Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **In this project most tasks are lessons the owner does themselves.** Each
> task says **Written by:** Claude or You. Claude writes only Tasks 1–2 and
> reviews every lesson.

**Goal:** A playable first loop. Join and get your own claim in the glacier
wall, mine blocks and ore by mouse or touch, watch your Warmth drain, black
out or head home, sell at the Great Hearth, then leave and rejoin with
everything intact.

**Architecture:**
- **Pure rules** (grid maths, world generation, mining, pack, warmth) live in
  `src/shared/Logic`. These modules contain no `require` calls and no Roblox
  globals, so automated tests can run them outside Studio with Lune.
- **The server** owns all game state through small services: data, claims,
  mining, economy and warmth.
- **The client** only sends requests and shows what happened: input, HUD and
  effects.
- Rojo syncs the repo into Studio.

**Tech Stack:**
- Roblox Studio, Luau (`.luau` files).
- Rojo 7.7.1 and Lune 0.11.2, installed with Rokit.
- ProfileStore 1.0.3, vendored.
- VS Code with the Rojo and Luau Language Server extensions; GitHub Desktop.

**Spec:** `docs/superpowers/specs/2026-12-11-hearthfront-design.md`. This plan
covers spec §12 build step 1 only. Steps 2 and 3 get their own plans once
this one is playable (see the roadmap at the end).

---

## How the lessons work

1. **Start:** in GitHub Desktop, click **Fetch origin** and then **Pull**, so you
   have Claude's latest changes.
2. **Learn:** tell Claude "Starting Lesson N". Claude explains the lesson's
   *Learn* ideas in plain words before you write anything.
3. **Build:** follow the steps. Using AI to help write code is fine. The plan
   gives you the exact names, files and tests so the pieces fit together.
4. **Check:**
   - Do the lesson's *Playtest check* in Studio.
   - If the lesson has automated tests, you can run `lune run tests/run` in the
     VS Code terminal. Claude runs them on review either way.
5. **Send:** in GitHub Desktop, write the commit message given in the lesson,
   click **Commit**, then **Push origin**. Tell Claude "Lesson N ready for
   review".
6. **Stuck?** Say "switch this lesson to Claude writes it". Claude will write
   it and walk you through it.

**Branch:** everyone works on `claude/gallant-babbage-q7tcex`. Always pull
before you start, so you don't end up with conflicting copies.

---

## Global Constraints

These apply to every task.

- **Server authority** (spec §3): "the server decides what gets mined, what
  anyone earns, and where things are placed. The client only asks and
  displays."
- **Logic modules** (`src/shared/Logic/*`) have **no `require` calls** and use
  **no Roblox globals** (no `Vector3`, `CFrame`, `game`, `workspace`). Anything
  they need comes in as arguments, usually `config` or `dims`.
- **`Config.luau` is numbers and strings only,** and is the only home for
  tunable numbers. Colours, materials and sound IDs go in `Theme.luau`.
- **Blocks:** "A block exists as a part only if it is solid and touches air or
  the outer face" (spec §10.2).
- **Phones:** "a tap-and-hold without moving mines; a drag still turns the
  camera" (spec §6.1).
- **Exact on-screen text:** "Pack full — head home" (spec §6.4).
- **Blacking out:** "lose half of each ore in your pack (rounded down). Nothing
  else is lost" (spec §6.3).
- **Server size:** 6 players, one claim each.
- **Grid coordinates** are 0-based: x ∈ [0, 23], y ∈ [0, 19], z ∈ [0, 79].
  Cell **index** is 1-based: `index = x + y·24 + z·480 + 1`.
- **Rojo owns the code folders:** never create scripts in Studio inside
  `ServerScriptService.Server`, `ReplicatedStorage.Shared` or
  `StarterPlayerScripts.Client`. Rojo will delete them.
- **Originality:** no copied names, art, UI or systems from the reference
  games (spec §2, Anti-goals).

## Review Focus

Five situations the spec implies but no automated test covers. The task that
owns each one includes a check for it.

1. **Leaving very early or mid-action.** A player leaves before their data
   loads, or while holding the mine button. Expected: no errors in Output, the
   claim is freed, and data is saved. → Task 9 and Task 13 checks.
2. **Remote abuse.** A cheater spams `MineHit`, sends far-away or hidden blocks,
   another player's slot, or garbage arguments. Expected: the server silently
   ignores it, and no block breaks faster than normal mining allows.
   → Task 10 check.
3. **Pack full while mining ore.** Expected: the block still breaks, the ore is
   not collected, and "Pack full — head home" shows until you sell.
   → Task 11 check.
4. **Resetting the character in the cold to dodge blackout loss.** *Decision
   (the spec doesn't cover this):* dying anywhere that isn't warm counts as a
   blackout and costs half the pack. → Task 12 check.
5. **Server stops right after digging** (Studio **Stop**, or a shutdown).
   Expected: on rejoin, the tunnels are still there. Mined cells are written
   right before every save. → Task 9 check.

---

## File map

| File | Job | Written by |
|---|---|---|
| `rokit.toml` | Pins Rojo 7.7.1 and Lune 0.11.2 | Claude (T1) |
| `default.project.json` | Maps `src/*` into Studio | Claude (T1) |
| `README.md` | Windows setup steps and the lesson routine | Claude (T1) |
| `.gitignore` | Ignores build output and the sourcemap | Claude (T1) |
| `src/shared/Config.luau` | Every tunable number for step 1 | Claude (T1) |
| `src/shared/Theme.luau` | Colours, materials, sound IDs | Claude (T1) |
| `src/shared/Remotes.luau` | Creates and finds RemoteEvents | Claude (T1) |
| `src/server/Main.server.luau` | Starts server services in order | Claude (T1); you uncomment lines |
| `src/client/Main.client.luau` | Starts client controllers | Claude (T1); you uncomment lines |
| `tests/run.luau`, `tests/expect.luau`, `tests/config.spec.luau` | Test runner, helpers, Config sanity checks | Claude (T1) |
| `third_party/ProfileStore/LICENSE` | ProfileStore's Apache-2.0 licence | Claude (T2) |
| `src/server/Packages/ProfileStore.luau` | Vendored ProfileStore 1.0.3 | Claude (T2) |
| `src/shared/Logic/MinedCodec.luau` + `tests/minedcodec.spec.luau` | Mined-cell set ⇄ save string | Claude (T2) |
| `src/server/Services/DataService.luau` | Loads and saves player data | Claude (T2) |
| `src/shared/Logic/Grid.luau` + `tests/grid.spec.luau` | Index maths, neighbours, exposure | You (L2) |
| `src/shared/Logic/WorldGen.luau` + `tests/worldgen.spec.luau` | Bands and ore from seed | You (L3) |
| `src/shared/Logic/Mining.luau` + `tests/mining.spec.luau` | Hardness and hits to break | You (L4) |
| `src/shared/Logic/Pack.luau` + `tests/pack.spec.luau` | Pack add, sell, blackout loss | You (L4) |
| `src/shared/Logic/Warmth.luau` + `tests/warmth.spec.luau` | Drain and refill maths | You (L5) |
| `src/server/World/ClaimGeometry.luau` | Slot positions, cell ⇄ world | You (L6) |
| `src/server/World/TownBuilder.luau` | Grey-box town, hearth, warm zones, claim shells | You (L6) |
| `src/server/World/BlockFactory.luau` | Makes one block part | You (L7) |
| `src/server/Services/ClaimService.luau` | Claims: assign, build, mine, save, free | You (L7) |
| `src/server/Services/EconomyService.luau` | Pack, coins, selling, blackout loss | You (L8, L9, L10) |
| `src/server/Services/MiningService.luau` | Checks and applies mining hits | You (L8) |
| `src/client/Controllers/MiningController.luau` | Mouse and touch mining input | You (L8) |
| `src/client/Controllers/EffectsController.luau` | Block-pop effects | You (L8) |
| `src/client/Controllers/HudController.luau` | HUD, sell tally, frost, blackout fade | You (L9, L10) |
| `src/server/Services/WarmthService.luau` | Warmth loop, depth, blackout | You (L10) |

In Studio this appears as:
- `ReplicatedStorage.Shared` (shared code)
- `ServerScriptService.Server` (server code)
- `StarterPlayer.StarterPlayerScripts.Client` (player code)

At runtime the server adds `Workspace.Town`, `Workspace.ClaimSlots`,
`Workspace.Claims` and `ReplicatedStorage.Remotes`.

---

## Task 1: Project setup and test harness

**Written by:** Claude

**Files:**
- Create: `rokit.toml`, `default.project.json`, `README.md`, `.gitignore`
- Create: `src/shared/Config.luau`, `src/shared/Theme.luau`,
  `src/shared/Remotes.luau`
- Create: `src/server/Main.server.luau`, `src/client/Main.client.luau`
- Create: `tests/run.luau`, `tests/expect.luau`, `tests/config.spec.luau`
- Create: empty folders with a `.gitkeep` file each:
  `src/shared/Logic`, `src/server/Services`, `src/server/World`,
  `src/server/Packages`, `src/client/Controllers`

**Interfaces:**
- Produces: `Config` with the values below.
- Produces: `Theme.Cells[cellType] = { color: Color3, material: Enum.Material }`.
- Produces: `Theme.Sounds = { swing: string, pop: string, sell: string, warning: string, blackout: string }`.
  An empty string means "no sound yet".
- Produces: `Remotes.get(name: string): RemoteEvent`. On the server it creates
  the event in `ReplicatedStorage.Remotes` if missing; on the client it
  `WaitForChild`s it. Names used in step 1: `"MineHit"`, `"BlockBroken"`,
  `"SoldOre"`, `"BlackedOut"`.
- Produces: `tests/expect.luau` with `equal(actual, expected, label?)`,
  `truthy(value, label?)`, `near(a, b, eps, label?)` and
  `between(value, lo, hi, label?)`. Each raises an error naming the label and
  both values.
- Produces: `tests/run.luau`.
  - It runs every spec listed in its `specs` table. Each lesson adds one line;
    no dynamic requires.
  - It prints `PASS`/`FAIL <spec> › <test>` for each test, then
    `All tests passed` or `N test(s) failed`, and exits with code 1 on any
    failure.

**`Config` values (copy exactly):**

```lua
Config.Grid = { width = 24, height = 20, depth = 80, blockSize = 6 }
Config.World = { claimCount = 6, ringApothem = 140, groundRadius = 200 }
Config.Camp = { warmDepthBlocks = 3, warmOutsideBlocks = 5 }
Config.Cells = { Air = 0, Snowpack = 1, BlueIce = 2, DeepIce = 3,
                 Frostcopper = 4, Glimmerite = 5, Emberstone = 6 }
Config.OreOrder = { "Frostcopper", "Glimmerite", "Emberstone" }        -- display & sell order
Config.OreRarityOrder = { "Emberstone", "Glimmerite", "Frostcopper" }  -- generation checks rarest first
Config.Ores = {
  Frostcopper = { cell = 4, price = 5,  hardnessBonus = 2, noiseScale = 6 },
  Glimmerite  = { cell = 5, price = 20, hardnessBonus = 2, noiseScale = 5 },
  Emberstone  = { cell = 6, price = 60, hardnessBonus = 2, noiseScale = 4 },
}
Config.Bands = {  -- oreThreshold: higher = rarer; a missing ore never appears in that band
  { name = "Snowpack", fromZ = 0,  toZ = 24, cell = 1, hardness = 3,  drain = 1.0,
    oreThreshold = { Frostcopper = <calibrated>, Glimmerite = <calibrated>, Emberstone = <calibrated> } },
  { name = "Blue Ice", fromZ = 25, toZ = 49, cell = 2, hardness = 6,  drain = 1.6,
    oreThreshold = { Glimmerite = <calibrated>, Emberstone = <calibrated> } },
  { name = "Deep Ice", fromZ = 50, toZ = 79, cell = 3, hardness = 10, drain = 2.5,
    oreThreshold = { Glimmerite = <calibrated>, Emberstone = <calibrated> } },
}
Config.TutorialOre = { {11,0,0}, {12,0,0}, {11,1,1}, {12,1,1}, {10,0,2}, {13,0,2} }
Config.Mining = { swingInterval = 0.25, reachBlocks = 3, reachToleranceStuds = 4,
                  pickDamage = { 1, 1.5, 2, 3, 4 }, thawHitMultiplier = 0.6,
                  crackShrink = 0.15, touchHoldSeconds = 0.15, touchDragPixels = 10 }
Config.Warmth = { max = 100, baseDrainPerSecond = 2, refillPerSecond = 20,
                  warningFraction = 0.25, blackoutLoseFraction = 0.5,
                  tickSeconds = 0.25, coatReductionPerLevel = 0.12 }
Config.Pack = { baseCapacity = 20 }
Config.Data = { storeName = "Hearthfront_Players_v1" }
```

`<calibrated>` thresholds: Claude sets them in Step 3 so that the WorldGen
algorithm pinned in Task 5 passes its distribution test with seed 12345.

- [ ] **Step 1: Install tools in the workspace**

  Run: `cargo install rojo --version 7.7.1 --locked` and
  `cargo install lune --version 0.11.2 --locked`.

  Expected: `rojo --version` prints `Rojo 7.7.1` and `lune --version` prints
  `lune 0.11.2`.

- [ ] **Step 2: Write `tests/config.spec.luau`**

  ```lua
  -- bands cover every z with no gaps
  for z = 0, Config.Grid.depth - 1 do  -- exactly one band has fromZ <= z <= toZ
  -- every name in OreOrder and OreRarityOrder exists in Config.Ores
  -- every ore's .cell equals Config.Cells[oreName]
  -- every TutorialOre cell is inside the grid and has z <= 2
  -- #Config.Mining.pickDamage == 5
  ```

  Run `lune run tests/run`. Expected: FAIL, because Config doesn't exist yet.

- [ ] **Step 3: Create every file listed above**

  - Calibrate the `<calibrated>` thresholds with a scratch copy of the Task 5
    algorithm. Don't commit that copy.
  - `Main.server.luau` contains the start lines below, commented out with
    the lesson that turns each one on:
    1. `DataService.start()` (Task 2)
    2. `TownBuilder.build(Config)` (L6)
    3. `ClaimService.start()` (L7)
    4. `EconomyService.start()` (L8)
    5. `MiningService.start()` (L8)
    6. `WarmthService.start()` (L10)

    It prints `[Hearthfront] server started`.
  - `Main.client.luau` contains the same kind of commented lines:
    1. `MiningController.start()` (L8)
    2. `EffectsController.start()` (L8)
    3. `HudController.start()` (L9)

    It prints `[Hearthfront] client started`.
  - `README.md` has the Windows setup from Task 3 and the lesson routine.

- [ ] **Step 4: Run tests and build**

  Run `lune run tests/run`. Expected: `All tests passed`.

  Run `rojo build default.project.json -o build/Hearthfront.rbxlx`.
  Expected: exits 0.

- [ ] **Step 5: Commit and push**

  ```bash
  git add -A && git commit -m "Set up Rojo project, config and test runner" && git push
  ```

---

## Task 2: Saving layer

**Written by:** Claude

**Files:**
- Create: `src/server/Packages/ProfileStore.luau`. This is ProfileStore 1.0.3,
  from the Wally package `lm-loleris/profilestore@1.0.3`, unmodified.
- Create: `third_party/ProfileStore/LICENSE` (kept outside `src` so Rojo
  doesn't sync it).
- Create: `src/shared/Logic/MinedCodec.luau` and `tests/minedcodec.spec.luau`.
- Create: `src/server/Services/DataService.luau`.
- Modify: `tests/run.luau` (add the minedcodec spec) and
  `src/server/Main.server.luau` (uncomment the DataService line).

**Interfaces:**
- `MinedCodec.encode(mined: {[number]: true}, cellCount: number): string`. A
  base64 bitset. **An empty set encodes to `""`.**
- `MinedCodec.decode(text: string, cellCount: number): {[number]: true}`.
  `""` decodes to `{}`.
- `DataService.TEMPLATE`:

  ```lua
  { coins = 0, pack = { Frostcopper = 0, Glimmerite = 0, Emberstone = 0 },
    seed = 0, minedBits = "", dataVersion = 1 }
  ```

  `seed = 0` means "not generated yet".
- `DataService.start()`
- `DataService.getData(player: Player): PlayerData?` returns nil until loaded.
- `DataService.waitForData(player: Player): PlayerData?` yields until loaded.
  It returns nil if the player leaves first.
- `DataService.onLoaded(callback: (Player, PlayerData) -> ())` also runs at
  once for players who are already loaded.
- `DataService.onBeforeSave(callback: (Player, PlayerData) -> ())` runs right
  before **every** save: autosave, leaving and shutdown. It is wired to
  ProfileStore's `Profile.OnSave`.
- `DataService.onBeforeRelease(callback: (Player, PlayerData) -> ())` runs in
  DataService's `PlayerRemoving` handler, **before** `EndSession()`.
- **Every callback must not yield.**

**Behaviour:**
- The profile key is `"Player_" .. player.UserId`.
- Start the session with `StartSessionAsync` and
  `Cancel = function() return player.Parent ~= Players end`, then call
  `AddUserId` and `Reconcile`.
- If the session ends elsewhere, kick with: "Your save was opened in another
  server. Please rejoin."
- If loading fails, kick with: "Couldn't load your save. Please rejoin."
- In Studio without API access, ProfileStore runs on its built-in mock and
  only warns. That's expected.
- After a successful load, print `[DataService] Loaded data for <Name>`.

- [ ] **Step 1: Write the failing MinedCodec tests**

  ```lua
  ["empty set encodes to empty string"] = expect.equal(MinedCodec.encode({}, 38400), "")
  ["empty string decodes to empty set"] = expect.equal(next(MinedCodec.decode("", 38400)), nil)
  ["round trip keeps exactly the same cells"] = -- mined = {[1]=true,[2]=true,[481]=true,[38400]=true}
      -- decode(encode(mined)) has those 4 keys and no others
  ["output is base64 only"] = -- encode(mined) matches "^[A-Za-z0-9+/=]+$"
  ["non-empty output has fixed length"] = expect.equal(#MinedCodec.encode({[5]=true}, 38400), 6400)
  ```

- [ ] **Step 2: Run the tests.** Run `lune run tests/run`. Expected: FAIL on the
  minedcodec spec.
- [ ] **Step 3: Implement MinedCodec, vendor ProfileStore, write DataService.**
- [ ] **Step 4: Run the tests and build.** Run `lune run tests/run`, expecting
  `All tests passed`, and `rojo build …`, expecting exit 0.
- [ ] **Step 5: Commit and push**

  ```bash
  git add -A && git commit -m "Add saving layer with ProfileStore and mined-cell codec" && git push
  ```

  The Studio check happens in Lesson 1, Task 3, Step 5.

---

## Task 3 (Lesson 1): Tools, Studio tour, first playtest

**Written by:** You

**Learn:**
- Studio's Explorer, Properties and Output windows.
- **Play** vs **Run**.
- What Rojo does.
- Server vs client, at a glance.
- Publishing a private place.

- [ ] **Step 1: Install** these on Windows:
  - Roblox Studio.
  - VS Code, with the **Rojo** and **Luau Language Server** extensions.
  - GitHub Desktop.
  - Rokit, from its GitHub releases. Run its installer, then run
    `rokit self-install` in a terminal.
- [ ] **Step 2: Get the project.**
  1. In GitHub Desktop, clone `Cooltrickguy/roblox-game-gpt` and switch to
     branch `claude/gallant-babbage-q7tcex`.
  2. Open the folder in VS Code.
  3. In the VS Code terminal, run `rokit install`, then
     `rojo plugin install`.
- [ ] **Step 3: Make the place.**
  1. In Studio, create a new **Baseplate** place.
  2. Delete `Baseplate` and `SpawnLocation` from Workspace. The game builds its
     own ground in Lesson 6.
  3. Check that `Workspace.StreamingEnabled` is ticked.
  4. Use **File → Publish to Roblox** to publish it as a new private
     experience named "Hearthfront (dev)".
  5. In **Game Settings → Security**, turn on **Enable Studio Access to API
     Services**.
  6. In **Game Settings → Places**, set max players to **6**.
- [ ] **Step 4: Connect Rojo.**
  1. In VS Code, run **Rojo: Open menu → Start** on `default.project.json`.
  2. In Studio's Rojo plugin, click **Connect**.

  Expected: `Shared`, `Server` and `Client` folders appear in Explorer.
- [ ] **Step 5: Playtest check.** Press **Play**. Output shows:
  - `[Hearthfront] server started`
  - `[DataService] Loaded data for <your name>`
  - `[Hearthfront] client started`

  Press **Stop**. Output shows no red errors.
- [ ] **Step 6: Save the place** with **File → Save to Roblox**. There's
  nothing to commit in this lesson; tell Claude "Lesson 1 done" with a
  screenshot of Output.

---

## Task 4 (Lesson 2): Grid — your first module and tests

**Written by:** You

**Learn:**
- ModuleScripts and `return` tables.
- Functions and tables.
- What a test is, and why we write it first.

**Files:**
- Create: `src/shared/Logic/Grid.luau`, `tests/grid.spec.luau`
- Modify: `tests/run.luau` (add `{ "grid", require("./grid.spec") }`)

**Interfaces:** `dims` is `Config.Grid`.
- `Grid.count(dims): number`
- `Grid.index(dims, x: number, y: number, z: number): number`
- `Grid.coords(dims, index: number): (number, number, number)`
- `Grid.inBounds(dims, x, y, z): boolean`
- `Grid.NEIGHBORS: { {number} }`: the 6 offsets `{±1,0,0}`, `{0,±1,0}`,
  `{0,0,±1}`.
- `Grid.neighborIndices(dims, index: number): {number}`: in-bounds neighbours
  only.
- `Grid.initialExposed(dims, mined: {[number]: true}): {[number]: true}`. These
  are the solid cells that need a part:
  - every z = 0 cell that isn't mined, plus
  - every in-bounds, not-mined neighbour of a mined cell.

- [ ] **Step 1: Write the failing tests** (`dims = {width=24,height=20,depth=80}`)

  ```lua
  expect.equal(Grid.count(dims), 38400)
  expect.equal(Grid.index(dims, 0,0,0), 1)
  expect.equal(Grid.index(dims, 23,19,79), 38400)
  expect.equal(Grid.index(dims, 1,0,0), 2); expect.equal(Grid.index(dims, 0,1,0), 25); expect.equal(Grid.index(dims, 0,0,1), 481)
  -- coords(index(7,13,42)) == 7, 13, 42
  -- inBounds: true for (0,0,0),(23,19,79); false for (-1,0,0),(24,0,0),(0,20,0),(0,0,80)
  -- NEIGHBORS: 6 entries, each with exactly one non-zero component equal to ±1
  expect.equal(#Grid.neighborIndices(dims, Grid.index(dims, 0,0,0)), 3)
  expect.equal(#Grid.neighborIndices(dims, Grid.index(dims, 5,5,5)), 6)
  -- initialExposed({}) has exactly 480 cells, all with z == 0
  -- initialExposed({[i(5,5,0)]=true}) has 480 cells; includes i(5,5,1); excludes i(5,5,0)
  -- initialExposed({[i(5,5,0)]=true,[i(5,5,1)]=true}) has 483 cells; includes i(5,5,2), i(4,5,1), i(6,5,1), i(5,4,1), i(5,6,1)
  ```

- [ ] **Step 2: Run the tests.** Run `lune run tests/run`. Expected: FAIL in
  the grid spec.
- [ ] **Step 3: Implement `Grid.luau`** to the interfaces above.
- [ ] **Step 4: Run the tests again.** Expected: `All tests passed`.
- [ ] **Step 5: Commit** with the message "Add Grid module with tests", push,
  and ask for review.

---

## Task 5 (Lesson 3): WorldGen — bands and ore from a seed

**Written by:** You

**Learn:**
- Seeds and determinism: the same input always gives the same output.
- `math.noise`.
- Why we save only what changed (the mined cells), not the whole world.

**Files:**
- Create: `src/shared/Logic/WorldGen.luau`, `tests/worldgen.spec.luau`
- Modify: `tests/run.luau`

**Interfaces:**
- `WorldGen.bandIndexAt(z: number, config): number` returns 1, 2 or 3.
- `WorldGen.cellType(seed: number, x, y, z, config): number`. Never returns
  `Air`.

**Algorithm (pinned; Config's thresholds were calibrated against it):**

```lua
-- 1. if (x,y,z) is in config.TutorialOre → return config.Cells.Frostcopper
-- 2. band = config.Bands[bandIndexAt(z)]
-- 3. for i, oreId in config.OreRarityOrder do
--      local threshold = band.oreThreshold[oreId]
--      if threshold then
--        local s = config.Ores[oreId].noiseScale
--        local o = (seed % 10007) * 0.618 + i * 101.3
--        if math.noise(x / s + o, y / s + o * 0.5, z / s - o) > threshold then
--          return config.Ores[oreId].cell
--        end
--      end
--    end
-- 4. return band.cell
```

- [ ] **Step 1: Write the failing tests**

  ```lua
  -- bandIndexAt: z 0→1, 24→1, 25→2, 49→2, 50→3, 79→3
  -- cellType is the same when called twice with the same arguments
  -- every Config.TutorialOre cell is Frostcopper for seeds 1 and 999
  -- seeds 1 and 2 differ somewhere in the slab z = 0..9
  -- no cell in band 1 is BlueIce or DeepIce; no cell in band 2 is Frostcopper
  -- distribution for seed 12345, as a fraction of each band's cells:
  --   band 1: Frostcopper between 0.04 and 0.15, Glimmerite 0.005–0.04, Emberstone 0.0005–0.01
  --   band 2: Glimmerite 0.04–0.15, Emberstone 0.01–0.06
  --   band 3: Glimmerite 0.04–0.15, Emberstone 0.04–0.15
  ```

- [ ] **Step 2: Run the tests.** Expected: FAIL in the worldgen spec.
- [ ] **Step 3: Implement `WorldGen.luau`** exactly as the algorithm above.
- [ ] **Step 4: Run the tests again.** Expected: `All tests passed`. If a
  distribution test fails, check your implementation against the algorithm
  before touching any thresholds.
- [ ] **Step 5: Commit** with the message "Add world generation with tests",
  push, and ask for review.

---

## Task 6 (Lesson 4): The rules of mining and the pack

**Written by:** You

**Learn:**
- Game rules as pure functions.
- `math.ceil`.
- Tables that change in place vs return values.

**Files:**
- Create: `src/shared/Logic/Mining.luau`, `tests/mining.spec.luau`
- Create: `src/shared/Logic/Pack.luau`, `tests/pack.spec.luau`
- Modify: `tests/run.luau`

**Interfaces:**
- `Mining.hardnessOf(cellType: number, z: number, config): number?`. This is
  the band hardness at z, plus `hardnessBonus` for ore. Returns nil for `Air`.
- `Mining.hitsToBreak(cellType, z, pickLevel: number, thawed: boolean, config): number?`.
  The formula is `max(1, ceil(hardness / pickDamage[pickLevel] × (thawed and thawHitMultiplier or 1)))`.
- `Mining.oreOf(cellType, config): string?` returns an ore id such as
  `"Frostcopper"`, or nil.
- `Pack.count(pack): number`.
- `Pack.add(pack, oreId: string, count: number, capacity: number): number`.
  Changes the pack in place and returns how many were actually added.
- `Pack.sellSummary(pack, config): SellSummary`, where:

  ```lua
  SellSummary = { total: number, lines: { { oreId: string, count: number, price: number, subtotal: number } } }
  ```

  Lines follow `config.OreOrder` and skip ores with a count of zero.
- `Pack.clear(pack)` sets every ore to 0 and keeps the keys.
- `Pack.blackoutLoss(pack, loseFraction: number): {[string]: number}` changes
  the pack in place and returns what was lost per ore. Lost =
  `floor(count × loseFraction)`.

- [ ] **Step 1: Write the failing tests**

  ```lua
  -- Mining
  expect.equal(Mining.hardnessOf(Cells.Snowpack, 0, Config), 3)
  expect.equal(Mining.hardnessOf(Cells.Frostcopper, 0, Config), 5)
  expect.equal(Mining.hardnessOf(Cells.Air, 0, Config), nil)
  expect.equal(Mining.hitsToBreak(Cells.Snowpack, 0, 1, false, Config), 3)
  expect.equal(Mining.hitsToBreak(Cells.BlueIce, 30, 1, false, Config), 6)
  expect.equal(Mining.hitsToBreak(Cells.DeepIce, 60, 5, false, Config), 3)
  expect.equal(Mining.hitsToBreak(Cells.Snowpack, 0, 1, true, Config), 2)
  expect.equal(Mining.hitsToBreak(Cells.Snowpack, 0, 5, true, Config), 1)
  expect.equal(Mining.oreOf(Cells.Glimmerite, Config), "Glimmerite")
  expect.equal(Mining.oreOf(Cells.Snowpack, Config), nil)
  -- Pack
  expect.equal(Pack.count({Frostcopper=2, Glimmerite=3, Emberstone=0}), 5)
  -- add 3 to a pack holding 19, capacity 20 → returns 1, count becomes 20
  -- add 1 to a full pack → returns 0
  -- sellSummary({Frostcopper=12, Glimmerite=0, Emberstone=1}) → total 120, 2 lines:
  --   {Frostcopper,12,5,60} then {Emberstone,1,60,60}
  -- clear → all three keys present and 0
  -- blackoutLoss({Frostcopper=5, Glimmerite=1, Emberstone=4}, 0.5) → returns {2,0,2}; pack becomes {3,1,2}
  ```

- [ ] **Step 2: Run the tests.** Expected: FAIL in the mining and pack specs.
- [ ] **Step 3: Implement `Mining.luau` and `Pack.luau`.**
- [ ] **Step 4: Run the tests again.** Expected: `All tests passed`.
- [ ] **Step 5: Commit** with the message "Add mining and pack rules with
  tests", push, and ask for review.

---

## Task 7 (Lesson 5): The rules of warmth

**Written by:** You

**Learn:**
- Rates over time (`dt`).
- Clamping a value between two limits.

**Files:**
- Create: `src/shared/Logic/Warmth.luau`, `tests/warmth.spec.luau`
- Modify: `tests/run.luau`

**Interfaces:**
- `Warmth.drainPerSecond(drainMultiplier: number, coatLevel: number, config): number`.
  The formula is `base × multiplier × (1 − coatReductionPerLevel × (coatLevel − 1))`.
- `Warmth.step(current: number, dt: number, isWarm: boolean, drainPerSecond: number, config): number`.
  Refills when warm and drains when cold, clamped to `[0, max]`.
- `Warmth.isWarning(current: number, config): boolean` is
  `current <= max × warningFraction`.

- [ ] **Step 1: Write the failing tests**

  ```lua
  expect.equal(Warmth.drainPerSecond(1.0, 1, Config), 2)
  expect.near(Warmth.drainPerSecond(1.6, 1, Config), 3.2, 1e-9)
  expect.equal(Warmth.drainPerSecond(2.5, 1, Config), 5)
  expect.near(Warmth.drainPerSecond(1.0, 3, Config), 1.52, 1e-9)
  expect.equal(Warmth.step(100, 1, false, 2, Config), 98)
  expect.equal(Warmth.step(1, 1, false, 2, Config), 0)
  expect.equal(Warmth.step(50, 1, true, 2, Config), 70)
  expect.equal(Warmth.step(95, 1, true, 2, Config), 100)
  expect.equal(Warmth.isWarning(25, Config), true)
  expect.equal(Warmth.isWarning(25.1, Config), false)
  expect.equal(Warmth.isWarning(0, Config), true)
  ```

- [ ] **Step 2: Run the tests.** Expected: FAIL in the warmth spec.
- [ ] **Step 3: Implement `Warmth.luau`.**
- [ ] **Step 4: Run the tests again.** Expected: `All tests passed`.
- [ ] **Step 5: Commit** with the message "Add warmth rules with tests", push,
  and ask for review.

---

## Task 8 (Lesson 6): Town and claim shells

**Written by:** You

**Learn:**
- Parts, `Anchored`, `CFrame` (position plus facing).
- Object space vs world space.
- CollectionService tags.
- ProximityPrompts.
- The command bar.

**Files:**
- Create: `src/server/World/ClaimGeometry.luau`,
  `src/server/World/TownBuilder.luau`
- Modify: `src/server/Main.server.luau` (uncomment the TownBuilder line)

**Interfaces:**
- `ClaimGeometry.slotOrigin(slot: number, config): CFrame`. This is the centre
  of the bottom edge of the slot's outer face, with `LookVector` pointing into
  the wall.

  ```lua
  angle = (slot - 1) * 2π / claimCount
  dir = Vector3.new(math.sin(angle), 0, math.cos(angle))
  pos = dir * ringApothem
  return CFrame.lookAt(pos, pos + dir)
  ```
- `ClaimGeometry.cellCFrame(origin: CFrame, x, y, z, config): CFrame` is
  `origin * CFrame.new((x − width/2 + 0.5)·B, (y + 0.5)·B, −(z + 0.5)·B)`,
  where B = blockSize.
- `ClaimGeometry.worldToCell(origin: CFrame, position: Vector3, config): (number, number, number)`.
  With `rel = origin:PointToObjectSpace(position)`:
  - `x = floor(rel.X/B + width/2)`
  - `y = floor(rel.Y/B)`
  - `z = floor(−rel.Z/B)`

  The result may be out of bounds; callers check with `Grid.inBounds`.
- `ClaimGeometry.campSpawnCFrame(origin: CFrame, config): CFrame`. A point 4
  blocks out from the face centre, 3 studs up, facing the wall.
- `TownBuilder.build(config)` creates:
  - **`Workspace.Town`:**
    - `Ground`: anchored, top surface at y = 0, radius `groundRadius`.
    - `GreatHearth`: a placeholder part with an amber `PointLight` and a
      `ProximityPrompt` (ActionText "Sell ore", ObjectText "Great Hearth",
      HoldDuration 0) tagged `SellPrompt`.
    - `TownWarmZone`: an invisible, non-colliding, non-querying cylinder of
      radius `ringApothem − 1` and height 60, tagged `WarmZone`.
  - **`Workspace.ClaimSlots.Slot<n>`, for n = 1…6:**
    - Shell slabs (left, right, top, floor) around the grid volume.
    - `AncientIce`, the back slab at z = depth.
    - `FrozenFace`, one slab filling the z = 0 layer, shown while the slot is
      free.
    - `CampWarmZone`, an invisible box tagged `WarmZone`. It covers the full
      claim width and height, from `warmOutsideBlocks` outside the face to
      `warmDepthBlocks` into the wall.
  - **`Workspace.Claims`:** an empty folder for live blocks.

- [ ] **Step 1: Implement both modules** and uncomment the TownBuilder line.
- [ ] **Step 2: Playtest check.** Press Play.
  - You should see six frozen faces in a ring around a crater, with the hearth
    in the middle.
  - Walk to the hearth: the **Sell ore** prompt appears. It doesn't do
    anything yet.
- [ ] **Step 3: Command-bar check.** While playing, in the server command bar,
  check that `worldToCell(origin, cellCFrame(origin, x,y,z, C).Position, C)`
  returns `x,y,z` for:
  - `(0,0,0)`, `(23,19,79)` and `(5,7,11)` in slot 1
  - `(5,7,11)` in slot 4
- [ ] **Step 4: Commit** with the message "Build grey-box town and claim
  shells", push, and ask for review.

---

## Task 9 (Lesson 7): Claims come alive — build, save, free

**Written by:** You

**Learn:**
- Server scripts reacting to players joining and leaving.
- Creating instances in code.
- "Whatever you load, you must save."

**Files:**
- Create: `src/server/World/BlockFactory.luau`,
  `src/server/Services/ClaimService.luau`
- Modify: `src/server/Main.server.luau` (uncomment the ClaimService line)

**Interfaces:**
- Consumes:
  - `DataService.onLoaded`, `onBeforeSave` and `onBeforeRelease`
  - `Grid.*`, `WorldGen.cellType`, `MinedCodec.*`
  - `ClaimGeometry.*`, `Theme.Cells`
- Produces:

  ```lua
  export type Claim = { slot: number, owner: Player, origin: CFrame, seed: number,
                        mined: {[number]: true}, parts: {[number]: BasePart}, folder: Folder }
  ClaimService.start()
  ClaimService.getClaimOf(player: Player): Claim?
  ClaimService.getClaimBySlot(slot: number): Claim?
  ClaimService.cellTypeAt(claim: Claim, index: number): number      -- Air if mined, else WorldGen
  ClaimService.mineCell(claim: Claim, index: number): number         -- returns the type that was there
  ClaimService.locate(position: Vector3): (Claim?, number?)          -- occupied claim containing position, and its z
  ClaimService.spawnAtCamp(player: Player)
  BlockFactory.make(claim: Claim, index: number, cellType: number): BasePart
  ```

**Behaviour:**
- **On load:**
  1. If `data.seed == 0`, set it to `Random.new():NextInteger(1, 2^31 − 1)`.
  2. Take the first free slot (1–6).
  3. Decode `data.minedBits`.
  4. Remove `FrozenFace` (set its Parent to nil and keep a reference).
  5. Create a folder `Workspace.Claims.Slot<n>`.
  6. Make a part for every index in `Grid.initialExposed`.
  7. Spawn the player at camp, now and on every `CharacterAdded`.
- **`onBeforeSave` and `onBeforeRelease`:** set
  `data.minedBits = MinedCodec.encode(claim.mined, Grid.count(dims))`.
  `onBeforeRelease` then destroys the folder, restores `FrozenFace` and frees
  the slot.
- **`mineCell`:**
  1. Error if `claim.parts[index]` is nil.
  2. Record the type that was there.
  3. Mark the cell mined and destroy its part.
  4. Make a part for each `Grid.neighborIndices` entry that isn't mined and
     has no part yet.
  5. Return the recorded type.
- **`BlockFactory.make`:**
  - A cube part of size `blockSize` at `ClaimGeometry.cellCFrame`.
  - `Anchored = true`, `CastShadow = false`.
  - Material and colour from `Theme.Cells[cellType]`.
  - Attributes `Slot`, `Cell` (the index) and `CellType`.
  - `Name = tostring(index)`, parented to `claim.folder`.

- [ ] **Step 1: Implement both modules** and uncomment the ClaimService line.
- [ ] **Step 2: Playtest check.**
  1. Press Play. Your slot's flat face is replaced by blocks, you spawn in
     front of it, and the tutorial ore is visible at the bottom centre.
  2. In the server command bar, run
     `ClaimService.mineCell(claim, Grid.index(dims, 11,0,0))`. The block
     disappears and the block behind it appears.
- [ ] **Step 3: Check saving and early exits** (Review Focus 1 and 5).
  1. Press Stop, then Play again. The hole is still there.
  2. Press Play and then Stop within about 1 second. Output shows no red
     errors.
- [ ] **Step 4: Commit** with the message "Build, save and free player claims",
  push, and ask for review.

---

## Task 10 (Lesson 8): Mining, end to end

**Written by:** You

**Learn:**
- RemoteEvents.
- "Never trust the client."
- Raycasting.
- Mouse vs touch input.
- Rate limiting.

**Files:**
- Create: `src/server/Services/EconomyService.luau`. This lesson adds only
  `start`, `addOre` and `refreshAttributes`.
- Create: `src/server/Services/MiningService.luau`
- Create: `src/client/Controllers/MiningController.luau`,
  `src/client/Controllers/EffectsController.luau`
- Modify: both `Main` scripts (uncomment the Economy, Mining and both
  controller lines)

**Interfaces:**
- **EconomyService:**
  - `start()` sets player attributes `Coins`, `PackCount` and `PackCapacity`
    when each player loads.
  - `addOre(player: Player, oreId: string, count: number): number` returns how
    many were added.
  - `refreshAttributes(player: Player)`.
  - Capacity is `Config.Pack.baseCapacity`.
- **Remotes:**
  - `MineHit` (client → server): `(slot: number, index: number)`.
  - `BlockBroken` (server → all clients):
    `(position: Vector3, cellType: number, collected: boolean, miner: Player)`.
- **`MiningService.start()` checks on every `MineHit` and silently ignores
  anything that fails:**
  1. `slot` and `index` are integers. Use `typeof` and `math.floor` checks.
  2. The claim at `slot` exists and its owner is the sender.
  3. `claim.parts[index]` exists, so the block is exposed.
  4. The character's root part is within
     `reachBlocks·blockSize + reachToleranceStuds` studs of the block.
  5. At least `swingInterval × 0.8` seconds have passed since this player's
     last accepted hit.
- **On an accepted hit:**
  1. Count hits per part, in a weak-keyed table (`{__mode = "k"}`).
  2. Work out `fraction = hits / Mining.hitsToBreak(type, z, 1, false, Config)`.
  3. Shrink the part to `blockSize × (1 − crackShrink × fraction)` and lerp its
     colour 40% × fraction toward white.
- **When hits reach the required number:**
  1. Look up `oreId = Mining.oreOf(type)`.
  2. Set `collected = oreId ~= nil and EconomyService.addOre(player, oreId, 1) == 1`.
  3. Call `ClaimService.mineCell`.
  4. Fire `BlockBroken` to everyone.
- **`MiningController.start()`:**
  - **PC:** hold the left mouse button to fire `MineHit` every
    `swingInterval`. The ray comes from
    `camera:ViewportPointToRay(UserInputService:GetMouseLocation())`.
  - **Touch:**
    - A touch that moves more than `touchDragPixels` is a camera drag and
      never mines.
    - A touch held still for `touchHoldSeconds` starts mining at that point,
      with the ray from `camera:ScreenPointToRay(input.Position.X, input.Position.Y)`.
    - Ignore input where `gameProcessedEvent` is true.
  - **Both:**
    - Use `RaycastParams` set to Include `{ Workspace.Claims }`.
    - Only target parts that have a `Cell` attribute and are within
      `reachBlocks·blockSize` studs.
    - Show a `SelectionBox` on the current target.
- **`EffectsController.start()`:** on `BlockBroken`, burst 12 particles at
  `position`, tinted with `Theme.Cells[cellType].color`. Play `Theme.Sounds.pop`
  unless it's an empty string.

- [ ] **Step 1: Implement the four modules** and uncomment their lines.
- [ ] **Step 2: Check on PC.** Hold click on a face block. It shrinks over 3
  swings and pops. Mine the tutorial ore at (11,0,0), then look in Explorer
  under **Players → you → Attributes**: `PackCount` is 1.

  Also check the tunnel size from spec §5.2:
  1. Dig a tunnel 1 block wide and 2 tall. You can walk through it.
  2. Dig a 1-block step. You can jump up it.
- [ ] **Step 3: Check on a phone.**
  1. Open **Test → Device** and pick a phone.
  2. Tap and hold a block: it mines.
  3. Drag across a block: the camera turns and nothing is mined.
- [ ] **Step 4: Check that cheating is blocked** (Review Focus 2). While
  playing, switch the command bar to **Client** and run each of these. Output
  should show no server errors for any of them.
  1. `for i = 1, 50 do game.ReplicatedStorage.Remotes.MineHit:FireServer(<your slot>, <a face block index>) end`.
     The block takes at most one hit and doesn't break.
  2. The same call with another player's slot number: nothing happens.
  3. The same call with a hidden block, such as
     `Grid.index(dims, 11,0,40)`: nothing happens.
  4. `MineHit:FireServer("x", {})`: nothing happens.
- [ ] **Step 5: Commit** with the message "Add mining with server checks and
  touch controls", push, and ask for review.

---

## Task 11 (Lesson 9): HUD and selling

**Written by:** You

**Learn:**
- Building UI in code.
- `Scale` vs `Offset` sizing.
- Attributes as a simple way to show server state on screen.
- `ProximityPrompt.Triggered`.

**Files:**
- Modify: `src/server/Services/EconomyService.luau` (add `sellAll` and hook up
  the `SellPrompt`)
- Create: `src/client/Controllers/HudController.luau`
- Modify: `src/client/Main.client.luau`

**Interfaces:**
- `EconomyService.sellAll(player: Player): SellSummary`.
  1. Uses `Pack.sellSummary`.
  2. Adds `total` to `data.coins`.
  3. Clears the pack and refreshes the attributes.
  4. Fires `SoldOre` to that player with the summary, including when the
     total is 0.
- `SoldOre` (server → one client): `(summary: SellSummary)`.
- **`HudController.start()`** builds a `ScreenGui` named `HUD` with:
  - **Top left:** a Warmth bar (wired up in Lesson 10) and a pack meter
    showing `PackCount / PackCapacity`.
  - **Top right:** Coins and Depth. The coin number counts up over 0.5 s when
    it changes.
  - **Bottom centre:** "Pack full — head home", visible whenever
    `PackCount >= PackCapacity`.
  - **Sell tally:** on `SoldOre`, show one line per sold ore (for example
    "Frostcopper ×12   60") and a "Total 120" line for 3 s. If the total is
    0, show "Nothing to sell yet".
  - **Phone sizing:** use Scale sizing with a `UISizeConstraint`, so text is
    never smaller than 14 px.

- [ ] **Step 1: Implement it.**
- [ ] **Step 2: Check selling.**
  1. Mine ore and watch the pack meter count up.
  2. Sell at the hearth: the tally shows and the coins count up.
  3. Press Stop, then Play: your coins are still there.
- [ ] **Step 3: Check a full pack** (Review Focus 3).
  1. Temporarily set `Config.Pack.baseCapacity = 3`.
  2. Fill your pack. "Pack full — head home" appears.
  3. Mine another ore block. It breaks, but `PackCount` stays at 3.
  4. Sell. The message disappears.
  5. Set the capacity back to 20.
- [ ] **Step 4: Check on a phone.** In the phone emulator, every HUD element is
  readable and nothing overlaps Roblox's own buttons.
- [ ] **Step 5: Commit** with the message "Add HUD and selling at the Great
  Hearth", push, and ask for review.

---

## Task 12 (Lesson 10): Warmth and blacking out

**Written by:** You

**Learn:**
- Game loops with `task.wait`.
- Checking whether a point is inside a box or a cylinder.
- `Humanoid.Died`.
- Tweens.

**Files:**
- Create: `src/server/Services/WarmthService.luau`
- Modify: `src/server/Services/EconomyService.luau` (add `applyBlackoutLoss`)
- Modify: `src/client/Controllers/HudController.luau` (warmth bar, frost,
  blackout fade, depth)
- Modify: `src/server/Main.server.luau`

**Interfaces:**
- `EconomyService.applyBlackoutLoss(player: Player): {[string]: number}` uses
  `Pack.blackoutLoss` with `blackoutLoseFraction`, then refreshes attributes.
- `WarmthService.start()`:
  - Keeps each player's warmth in memory. It starts at `max` and resets on
    every spawn.
  - Every `tickSeconds`, for each loaded player with a character:
    1. **Warm?** The root part is inside any part tagged `WarmZone`. For a
       `Block` part, use an object-space box test. For a `Cylinder` part, the
       axis is X: test `|rel.X| ≤ size.X/2` and `√(rel.Y² + rel.Z²) ≤ size.Y/2`.
    2. **Where?** `claim, z = ClaimService.locate(pos)`. The multiplier is that
       band's `drain` inside a claim, otherwise 1.0.
    3. Update warmth with `Warmth.step(…, Warmth.drainPerSecond(mult, 1, Config), Config)`.
    4. Set the player attributes `Warmth` (rounded to 0.1) and `Depth`
       (z, or 0 outside a claim).
    5. If warmth reaches 0, black out.
- `WarmthService.blackout(player: Player)`:
  1. `lost = applyBlackoutLoss(player)`.
  2. `ClaimService.spawnAtCamp(player)`.
  3. Set warmth to max.
  4. `BlackedOut:FireClient(player, lost)`.
- **Dying** (*decision*, Review Focus 4): on `Humanoid.Died`, if the death
  position isn't warm, call `applyBlackoutLoss` and fire `BlackedOut`. The
  player then respawns at camp as normal.
- `BlackedOut` (server → one client): `(lost: {[string]: number})`.
- **HUD additions:**
  - The warmth bar fill is `Warmth / 100`, tweened over `tickSeconds`. The
    server sends steps; the client shows a smooth bar (spec §6.3).
  - A frost overlay fades from transparency 1 at 25% warmth to 0.55 at 0.
  - `Theme.Sounds.warning` plays once each time warmth crosses below 25%.
  - **On `BlackedOut`:**
    1. Fade to black over 0.4 s and hold for 0.8 s.
    2. Show "You blacked out — half your pack was lost."
    3. Fade back over 0.6 s.
  - The depth label reads "Depth 12".

- [ ] **Step 1: Implement it.**
- [ ] **Step 2: Check warmth.**
  1. At camp, Warmth stays at 100.
  2. Dig more than 3 blocks in. It drains about 2 per second.
  3. At 25 or below, frost appears.
  4. At 0, the screen fades and you wake at camp. A pack of 5 Frostcopper
     becomes 3.
- [ ] **Step 3: Check resets** (Review Focus 4). Reset your character from the
  Roblox menu:
  - **In the cold:** your pack halves.
  - **At camp:** you lose nothing.
- [ ] **Step 4: Commit** with the message "Add warmth, depth and blackout",
  push, and ask for review.

---

## Task 13: Milestone check — "The Loop" is done

**Written by:** You (playtest) and Claude (whole-branch review)

- [ ] **Step 1: Run the spec's "done when"** (spec §12, step 1) in one session:
  1. Mine.
  2. Run low on warmth.
  3. Sell.
  4. Stop, then Play.
  5. Confirm that coins, pack, seed (the same ore layout) and tunnels are all
     intact.
- [ ] **Step 2: Check two players.**
  1. Open **Test → Clients and Servers** and start 2 players.
  2. Each gets a different slot.
  3. Player 2 cannot mine player 1's blocks.
  4. Close player 1's window. Their slot returns to a frozen face, and Output
     shows no errors.
- [ ] **Step 3: Check performance.**
  1. Dig for 10 minutes.
  2. In the server command bar, run `#workspace.Claims:GetDescendants()`. The
     result should be under 3,000.
  3. Play in the phone emulator and confirm it feels smooth.
- [ ] **Step 4: Claude reviews the whole branch.** This covers server
  authority, the Review Focus items, `lune run tests/run`, and
  `rojo build`. Fix whatever comes up.
- [ ] **Step 5: Tag it.** In GitHub Desktop, commit any fixes with the message
  "Finish build step 1: the loop" and push. Claude then writes the plan for
  build step 2.

---

## Roadmap: build steps 2 and 3

Each step gets its own detailed plan, written after the previous one is
playable.

**Step 2 — Heat and machines:**
- Lesson 11: Workbench and upgrade tracks (Pick, Pack, Coat), with the
  level-3 forks.
- Lesson 12: Heaters, with placement mode, warm spheres, limits and the free
  first heater.
- Lesson 13: The thaw look, faster mining when thawed, and the wall-face glow.
- Lesson 14: The Supply Cabin landmark.
- Lesson 15: Augers and hoppers.

**Step 3 — Ready to publish:**
- Lesson 16: Visiting rules and owner signs.
- Lesson 17: Tutorial quests and the guide trail.
- Lesson 18: Leaderboards.
- Lesson 19: Warm Welcome.
- Lesson 20: Badges.
- Lesson 21: Cold and warm atmosphere, sounds, the ore icon flying to your
  pack, and a visible pickaxe with a swing animation.
- Lesson 22: Phone polish and performance.
- Lesson 23: Publishing checklist.
