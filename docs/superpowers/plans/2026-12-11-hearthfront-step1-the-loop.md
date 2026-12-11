# Hearthfront — Build Step 1 ("The Loop") Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **Execution:** Claude implements every task in this session (native
> execution). The owner doesn't write code. They do a one-time setup (Task 3)
> and four **playtest checkpoints** (CP0–CP3), because only their PC can run
> Roblox Studio.

**Goal:** A playable first loop. Join and get your own claim in the glacier
wall, mine blocks and ore by mouse or touch, watch your Warmth drain, black
out or head home, sell at the Great Hearth, then leave and rejoin with
everything intact. Grey boxes only.

**Architecture:**
- **Pure rules** (grid maths, world generation, mining, pack, warmth) live in
  `src/shared/Logic`. These modules contain no `require` calls and no Roblox
  globals, so Lune can test them in the cloud workspace.
- **The server** owns all game state through small services: data, claims,
  mining, economy and warmth.
- **The client** only sends requests and shows what happened.
- Each version is built with Rojo and uploaded to the owner's experience
  through Roblox Open Cloud.
- A **Studio self-check** prints PASS/FAIL to Output on every Studio Play.
- A **Studio-only dev panel** lets the owner set up test situations with one
  click.

**Tech Stack:**
- Roblox Studio, Luau (`.luau` files).
- Rojo 7.7.1 and Lune 0.11.2, installed with cargo in the workspace.
- ProfileStore 1.0.3, vendored.
- Roblox Open Cloud place publishing API.

**Spec:** `docs/superpowers/specs/2026-12-11-hearthfront-design.md`. This plan
covers spec §12 build step 1 only. Steps 2 and 3 get their own plans once
this one is playable (see the roadmap at the end).

---

## Global Constraints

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
- **Studio-only tools** (self-check and dev panel) must do nothing when
  `RunService:IsStudio()` is false. The dev remote isn't even created in live
  servers.
- **Uploads use `versionType=Saved`** and overwrite the place. Nothing the game
  needs may live only in Studio.
- **Before every upload:** `lune run tests/run` passes and the `rojo build`
  succeeds.
- **Originality:** no copied names, art, UI or systems from the reference
  games (spec §2, Anti-goals).

## Review Focus

Five situations the spec implies but no Lune test covers. Each has a check in
the task that owns it.

1. **Leaving very early or mid-action.** Expected: no errors in Output, the
   claim is freed, and data is saved. → Task 9 self-check; CP1 step 5; CP3
   step 2.
2. **Remote abuse:** spammed, far, hidden, other-slot or garbage `MineHit`
   calls. Expected: silently ignored, and no faster breaking. → Task 10's
   `checkHit` self-checks.
3. **Pack full while mining ore.** Expected: the block breaks, the ore isn't
   collected, and "Pack full — head home" shows until you sell. → CP2, using
   the dev panel's **Fill pack** button.
4. **Resetting the character in the cold to dodge blackout loss.** *Decision:*
   dying anywhere that isn't warm costs half the pack. → CP2 step 6.
5. **Server stops right after digging.** Expected: the tunnels are still there
   on rejoin, because mined cells are written right before every save.
   → CP1 step 4.

---

## File map

| File | Job | Task |
|---|---|---|
| `rokit.toml` | Pins Rojo 7.7.1 and Lune 0.11.2 (in case Rokit is used later) | T1 |
| `default.project.json` | Maps `src/*` into the place; sets `Workspace.StreamingEnabled = true` | T1 |
| `scripts/upload.sh`, `scripts/place.env` | Build the place and upload it through Open Cloud; experience and place IDs | T1, T3 |
| `README.md`, `.gitignore` | How the project works; ignores build output | T1 |
| `src/shared/Config.luau`, `Theme.luau`, `Remotes.luau` | Numbers; colours, materials and sounds; RemoteEvents | T1 |
| `src/server/Main.server.luau`, `src/client/Main.client.luau` | Start services and controllers in order | T1, then each task |
| `tests/run.luau`, `expect.luau`, `config.spec.luau` | Lune test runner, helpers, Config sanity checks | T1 |
| `src/server/Packages/ProfileStore.luau`, `third_party/ProfileStore/LICENSE` | Vendored ProfileStore 1.0.3 and its Apache-2.0 licence | T2 |
| `src/shared/Logic/MinedCodec.luau` + spec | Mined-cell set ⇄ save string | T2 |
| `src/server/Services/DataService.luau` | Loads and saves player data | T2 |
| `src/shared/Logic/Grid.luau` + spec | Index maths, neighbours, exposure | T4 |
| `src/shared/Logic/WorldGen.luau` + spec | Bands and ore from seed | T5 |
| `src/shared/Logic/Mining.luau`, `Pack.luau` + specs | Hardness and hits to break; pack rules | T6 |
| `src/shared/Logic/Warmth.luau` + spec | Drain and refill maths | T7 |
| `src/server/Dev/SelfCheck.luau` | Studio-only PASS/FAIL report | T8, extended later |
| `src/server/World/ClaimGeometry.luau`, `TownBuilder.luau` | Slot positions, cell ⇄ world; grey-box town and shells | T8 |
| `src/server/World/BlockFactory.luau`, `src/server/Services/ClaimService.luau` | Block parts; claims (assign, build, mine, save, free) | T9 |
| `src/server/Services/EconomyService.luau` | Pack, coins, selling, blackout loss | T10–T12 |
| `src/server/Services/MiningService.luau` | Checks and applies mining hits | T10 |
| `src/client/Controllers/MiningController.luau`, `EffectsController.luau` | Mouse and touch input; block-pop effects | T10 |
| `src/client/Controllers/HudController.luau` | HUD, sell tally, frost, blackout fade | T11, T12 |
| `src/server/Dev/DevService.luau`, `src/client/Controllers/DevPanel.luau` | Studio-only test buttons | T11, T12 |
| `src/server/Services/WarmthService.luau` | Warmth loop, depth, blackout | T12 |

At runtime the server adds `Workspace.Town`, `Workspace.ClaimSlots`,
`Workspace.Claims` and `ReplicatedStorage.Remotes`.

---

## Task 1: Project setup, test harness, upload script

**Files:**
- Create every T1 file in the file map.
- Create empty folders with a `.gitkeep` file each: `src/shared/Logic`,
  `src/server/Services`, `src/server/World`, `src/server/Dev`,
  `src/server/Packages`, `src/client/Controllers`.

**Interfaces:**
- Produces: `Config` with the values below.
- Produces: `Theme.Cells[cellType] = { color: Color3, material: Enum.Material }`.
  These are grey-box colours, one distinct tint per cell type.
- Produces: `Theme.Sounds = { swing, pop, sell, warning, blackout: string }`.
  An empty string means "no sound yet".
- Produces: `Remotes.get(name: string): RemoteEvent`. On the server it creates
  the event in `ReplicatedStorage.Remotes` if missing; on the client it
  `WaitForChild`s it. Names: `"MineHit"`, `"BlockBroken"`, `"SoldOre"`,
  `"BlackedOut"`, `"DevAction"`.
- Produces: `tests/expect.luau` with `equal(actual, expected, label?)`,
  `truthy(value, label?)`, `near(a, b, eps, label?)` and
  `between(value, lo, hi, label?)`.
- Produces: `tests/run.luau`.
  - It runs the specs listed in its `specs` table (no dynamic requires).
  - It prints `PASS`/`FAIL <spec> › <test>` for each test, then
    `All tests passed` or `N test(s) failed`, and exits 1 on any failure.
- Produces: `scripts/upload.sh`. It sources `scripts/place.env`
  (`UNIVERSE_ID`, `PLACE_ID`) and then:
  1. Runs the tests.
  2. Runs `rojo build default.project.json -o build/Hearthfront.rbxlx`.
  3. Runs
     `curl -X POST "https://apis.roblox.com/universes/v1/$UNIVERSE_ID/places/$PLACE_ID/versions?versionType=Saved" -H "x-api-key: proxy-injected" -H "Content-Type: application/xml" --data-binary @build/Hearthfront.rbxlx`.

  The real key is injected by the workspace proxy. The script prints the
  returned `versionNumber`.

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

`<calibrated>` thresholds are set in Task 5, Step 3, so that the pinned
algorithm passes the distribution test.

- [ ] **Step 1: Install the tools.**

  Run: `cargo install rojo --version 7.7.1 --locked` and
  `cargo install lune --version 0.11.2 --locked`.

  Expected: `rojo --version` prints 7.7.1 and `lune --version` prints 0.11.2.
- [ ] **Step 2: Write `tests/config.spec.luau`.** It checks that:
  - bands cover z = 0…79 with no gaps or overlaps
  - every name in `OreOrder` and `OreRarityOrder` exists in `Ores`
  - every ore's `.cell` equals `Config.Cells[name]`
  - every `TutorialOre` cell is in bounds with z ≤ 2
  - `#pickDamage == 5`
  - every band's `oreThreshold` is a number

  Until Task 5 the thresholds are temporary placeholder numbers.

  Run `lune run tests/run`. Expected: FAIL, because Config doesn't exist yet.
- [ ] **Step 3: Create the rest of the T1 files.**
  - `Main.server.luau` contains the start lines below, commented out with the
    task that turns each one on:
    1. `DataService.start()` (T2)
    2. `TownBuilder.build(Config)` (T8)
    3. `ClaimService.start()` (T9)
    4. `EconomyService.start()` (T10)
    5. `MiningService.start()` (T10)
    6. `DevService.start()` (T11)
    7. `WarmthService.start()` (T12)
    8. `SelfCheck.start()` (T8)

    It prints `[Hearthfront] server started`.
  - `Main.client.luau` does the same for:
    1. `MiningController.start()` (T10)
    2. `EffectsController.start()` (T10)
    3. `HudController.start()` (T11)
    4. `DevPanel.start()` (T11)

    It prints `[Hearthfront] client started`.
- [ ] **Step 4: Run the tests and build.** Run `lune run tests/run`, expecting
  `All tests passed`. Run `rojo build …`, expecting exit 0.
- [ ] **Step 5: Commit and push.**

  ```bash
  git add -A && git commit -m "Set up Rojo project, config, tests and upload script" && git push
  ```

---

## Task 2: Saving layer

**Files:**
- Create: the T2 files in the file map.
- Modify: `tests/run.luau`.
- Modify: `Main.server.luau` (uncomment DataService).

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
- `DataService.getData(player): PlayerData?`
- `DataService.waitForData(player): PlayerData?` yields, and returns nil if
  the player leaves first.
- `DataService.onLoaded(cb: (Player, PlayerData) -> ())` also runs at once for
  players who are already loaded.
- `DataService.onBeforeSave(cb)` is wired to ProfileStore's `Profile.OnSave`,
  so it runs before every autosave, leave save and shutdown save.
- `DataService.onBeforeRelease(cb)` runs in DataService's `PlayerRemoving`
  handler, **before** `EndSession()`.
- **Callbacks must not yield.**

**Behaviour:**
- The profile key is `"Player_" .. UserId`.
- Start the session with
  `StartSessionAsync(key, { Cancel = function() return player.Parent ~= Players end })`,
  then call `AddUserId` and `Reconcile`.
- If the session ends elsewhere, kick with: "Your save was opened in another
  server. Please rejoin."
- If loading fails, kick with: "Couldn't load your save. Please rejoin."
- After a successful load, print `[DataService] Loaded data for <Name>`.

- [ ] **Step 1: Write the failing MinedCodec tests**

  ```lua
  expect.equal(MinedCodec.encode({}, 38400), "")
  expect.equal(next(MinedCodec.decode("", 38400)), nil)
  -- round trip of {[1]=true,[2]=true,[481]=true,[38400]=true} returns exactly those 4 keys
  -- encode output matches "^[A-Za-z0-9+/=]+$"
  expect.equal(#MinedCodec.encode({[5]=true}, 38400), 6400)
  ```
- [ ] **Step 2: Run the tests.** Run `lune run tests/run`. Expected: FAIL in
  the minedcodec spec.
- [ ] **Step 3: Implement it.** Vendor ProfileStore 1.0.3 from the Wally package
  `lm-loleris/profilestore@1.0.3`, unmodified, and write MinedCodec and
  DataService.
- [ ] **Step 4: Run the tests and build.** Expected: `All tests passed`, and
  the build exits 0.
- [ ] **Step 5: Commit and push** with the message "Add saving layer with
  ProfileStore and mined-cell codec".

---

## Task 3: Owner setup, upload pipeline, checkpoint CP0

**Owner (one time, Claude guides each step in chat):**

- [ ] **Step 1: Install Studio.** Install Roblox Studio on Windows and sign in.
- [ ] **Step 2: Create the experience.**
  1. Create a new **Baseplate** place.
  2. Use **File → Publish to Roblox** to publish it as a new private
     experience named "Hearthfront (dev)".
  3. In **Game Settings → Security**, turn on **Enable Studio Access to API
     Services**.
  4. In **Game Settings → Places**, set the place's max players to **6**.
- [ ] **Step 3: Send Claude the IDs.** In the Creator Hub, copy the
  experience's **Universe ID** and **Start Place ID** and send both to Claude.
  They aren't secret.
- [ ] **Step 4: Create the API key.**
  1. In **Creator Hub → Open Cloud → API Keys**, create a key named
     "Hearthfront uploads".
  2. Give it the **universe-places** system with **Write** access for this
     experience only.
  3. Set the accepted IP addresses to `0.0.0.0/0`, because the cloud
     workspace has no fixed IP.
  4. Generate the key and paste it into the **secure form** Claude opens.
     Never paste it in chat.

**Claude:**

- [ ] **Step 5: Store the key.** Call `get_environment`, then
  `request_credential` for host `apis.roblox.com` with header `x-api-key`.
  Write the IDs into `scripts/place.env`.
- [ ] **Step 6: Upload.** Run `scripts/upload.sh`. Expected: a JSON reply
  containing `versionNumber`.
- [ ] **Step 7: Commit and push** with the message "Point upload script at the
  dev experience".

**Checkpoint CP0 (owner):**

1. Close the place in Studio and reopen it from **My Experiences**, so you get
   the uploaded version.
2. Press **Play**.
3. Output shows `[Hearthfront] server started`,
   `[DataService] Loaded data for <you>` and `[Hearthfront] client started`.
4. Press **Stop**. There should be no red errors.

Send Claude a screenshot of Output.

---

## Task 4: Grid

**Files:**
- Create: `src/shared/Logic/Grid.luau`, `tests/grid.spec.luau`
- Modify: `tests/run.luau`

**Interfaces:** `dims` is `Config.Grid`.
- `Grid.count(dims): number`
- `Grid.index(dims, x, y, z): number`
- `Grid.coords(dims, index): (number, number, number)`
- `Grid.inBounds(dims, x, y, z): boolean`
- `Grid.NEIGHBORS: { {number} }`: the 6 offsets.
- `Grid.neighborIndices(dims, index): {number}`: in-bounds neighbours only.
- `Grid.initialExposed(dims, mined: {[number]: true}): {[number]: true}`. These
  are the solid cells that need a part:
  - every z = 0 cell that isn't mined, plus
  - every in-bounds, not-mined neighbour of a mined cell.

- [ ] **Step 1: Write the failing tests.** `i(x,y,z)` is shorthand for
  `Grid.index(dims, x,y,z)`.

  ```lua
  expect.equal(Grid.count(dims), 38400)
  expect.equal(i(0,0,0), 1); expect.equal(i(23,19,79), 38400)
  expect.equal(i(1,0,0), 2); expect.equal(i(0,1,0), 25); expect.equal(i(0,0,1), 481)
  -- coords(i(7,13,42)) == 7, 13, 42
  -- inBounds: true for (0,0,0),(23,19,79); false for (-1,0,0),(24,0,0),(0,20,0),(0,0,80)
  -- NEIGHBORS: 6 entries, each with exactly one non-zero component equal to ±1
  expect.equal(#Grid.neighborIndices(dims, i(0,0,0)), 3)
  expect.equal(#Grid.neighborIndices(dims, i(5,5,5)), 6)
  -- initialExposed({}) has exactly 480 cells, all with z == 0
  -- initialExposed({[i(5,5,0)]=true}) has 480 cells; includes i(5,5,1); excludes i(5,5,0)
  -- initialExposed({[i(5,5,0)]=true,[i(5,5,1)]=true}) has 483 cells; includes i(5,5,2), i(4,5,1), i(6,5,1), i(5,4,1), i(5,6,1)
  ```
- [ ] **Step 2: Run the tests.** Expected: FAIL in the grid spec.
- [ ] **Step 3: Implement `Grid.luau`.**
- [ ] **Step 4: Run the tests again.** Expected: `All tests passed`.
- [ ] **Step 5: Commit** with the message "Add Grid module with tests".

---

## Task 5: WorldGen

**Files:**
- Create: `src/shared/Logic/WorldGen.luau`, `tests/worldgen.spec.luau`
- Modify: `tests/run.luau`, `src/shared/Config.luau` (thresholds)

**Interfaces:**
- `WorldGen.bandIndexAt(z, config): number` returns 1, 2 or 3.
- `WorldGen.cellType(seed, x, y, z, config): number`. Never returns `Air`.

**Algorithm (pinned):**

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
  --   band 1: Frostcopper 0.04–0.15, Glimmerite 0.005–0.04, Emberstone 0.0005–0.01
  --   band 2: Glimmerite 0.04–0.15, Emberstone 0.01–0.06
  --   band 3: Glimmerite 0.04–0.15, Emberstone 0.04–0.15
  ```
- [ ] **Step 2: Run the tests.** Expected: FAIL in the worldgen spec.
- [ ] **Step 3: Implement the algorithm exactly.** Then set the `Config`
  thresholds so the distribution test lands near the middle of each range.
- [ ] **Step 4: Run the tests again.** Expected: `All tests passed`.
- [ ] **Step 5: Commit** with the message "Add world generation with tests".

---

## Task 6: Mining and pack rules

**Files:**
- Create: `src/shared/Logic/Mining.luau`, `Pack.luau`, `tests/mining.spec.luau`,
  `tests/pack.spec.luau`
- Modify: `tests/run.luau`

**Interfaces:**
- `Mining.hardnessOf(cellType, z, config): number?`. This is the band hardness
  at z, plus `hardnessBonus` for ore. Returns nil for `Air`.
- `Mining.hitsToBreak(cellType, z, pickLevel, thawed: boolean, config): number?`.
  The formula is
  `max(1, ceil(hardness / pickDamage[pickLevel] × (thawed and thawHitMultiplier or 1)))`.
- `Mining.oreOf(cellType, config): string?`
- `Pack.count(pack): number`
- `Pack.add(pack, oreId, count, capacity): number`. Changes the pack in place
  and returns how many were added.
- `Pack.sellSummary(pack, config): SellSummary`, where:

  ```lua
  SellSummary = { total: number, lines: { { oreId, count, price, subtotal } } }
  ```

  Lines follow `OreOrder` and skip zero counts.
- `Pack.clear(pack)` sets every ore to 0 and keeps the keys.
- `Pack.blackoutLoss(pack, loseFraction): {[string]: number}` changes the pack
  in place. Lost = `floor(count × loseFraction)`.

- [ ] **Step 1: Write the failing tests**

  ```lua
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
  expect.equal(Pack.count({Frostcopper=2, Glimmerite=3, Emberstone=0}), 5)
  -- add 3 to a pack holding 19, capacity 20 → returns 1, count becomes 20
  -- add 1 to a full pack → returns 0
  -- sellSummary({Frostcopper=12, Glimmerite=0, Emberstone=1}) → total 120;
  --   lines {Frostcopper,12,5,60} then {Emberstone,1,60,60}
  -- clear → all three keys present and 0
  -- blackoutLoss({Frostcopper=5, Glimmerite=1, Emberstone=4}, 0.5) → returns {2,0,2}; pack becomes {3,1,2}
  ```
- [ ] **Step 2: Run the tests.** Expected: FAIL in the mining and pack specs.
- [ ] **Step 3: Implement both modules.**
- [ ] **Step 4: Run the tests again.** Expected: `All tests passed`.
- [ ] **Step 5: Commit** with the message "Add mining and pack rules with
  tests".

---

## Task 7: Warmth rules

**Files:**
- Create: `src/shared/Logic/Warmth.luau`, `tests/warmth.spec.luau`
- Modify: `tests/run.luau`

**Interfaces:**
- `Warmth.drainPerSecond(drainMultiplier, coatLevel, config): number`. The
  formula is
  `baseDrainPerSecond × multiplier × (1 − coatReductionPerLevel × (coatLevel − 1))`.
- `Warmth.step(current, dt, isWarm, drainPerSecond, config): number`. Refills
  when warm and drains when cold, clamped to `[0, max]`.
- `Warmth.isWarning(current, config): boolean` is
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
- [ ] **Step 3: Implement it.**
- [ ] **Step 4: Run the tests again.** Expected: `All tests passed`.
- [ ] **Step 5: Commit** with the message "Add warmth rules with tests".

---

## Task 8: Town, claim shells, Studio self-check

**Files:**
- Create: `src/server/World/ClaimGeometry.luau`, `TownBuilder.luau`,
  `src/server/Dev/SelfCheck.luau`
- Modify: `Main.server.luau`

**Interfaces:**
- `ClaimGeometry.slotOrigin(slot, config): CFrame`. This is the centre of the
  bottom edge of the slot's outer face, with `LookVector` pointing into the
  wall.

  ```lua
  angle = (slot - 1) * 2π / claimCount
  dir = Vector3.new(math.sin(angle), 0, math.cos(angle))
  pos = dir * ringApothem
  return CFrame.lookAt(pos, pos + dir)
  ```
- `ClaimGeometry.cellCFrame(origin, x, y, z, config): CFrame` is
  `origin * CFrame.new((x − width/2 + 0.5)·B, (y + 0.5)·B, −(z + 0.5)·B)`,
  where B = blockSize.
- `ClaimGeometry.worldToCell(origin, position, config): (number, number, number)`.
  With `rel = origin:PointToObjectSpace(position)`:
  - `x = floor(rel.X/B + width/2)`
  - `y = floor(rel.Y/B)`
  - `z = floor(−rel.Z/B)`
- `ClaimGeometry.campSpawnCFrame(origin, config): CFrame`. A point 4 blocks out
  from the face centre, 3 studs up, facing the wall.
- `TownBuilder.build(config)` creates:
  - **`Workspace.Town`:**
    - `Ground`: top at y = 0, radius `groundRadius`.
    - `GreatHearth`: a placeholder part with an amber `PointLight` and a
      `ProximityPrompt` (ActionText "Sell ore", ObjectText "Great Hearth",
      HoldDuration 0) tagged `SellPrompt`.
    - `TownWarmZone`: an invisible, non-colliding, non-querying cylinder of
      radius `ringApothem − 1` and height 60, tagged `WarmZone`.
  - **`Workspace.ClaimSlots.Slot<n>`, for n = 1…6:**
    - Shell slabs (left, right, top, floor).
    - `AncientIce`, the back slab at z = depth.
    - `FrozenFace`, filling the z = 0 layer.
    - `CampWarmZone`, a box tagged `WarmZone`. It covers the full claim width
      and height, from `warmOutsideBlocks` outside the face to
      `warmDepthBlocks` into the wall.
  - **`Workspace.Claims`:** an empty folder for live blocks.
- `SelfCheck.add(name: string, check: (player: Player) -> ())`. A check fails
  by raising an error.
- `SelfCheck.start()` does nothing outside Studio. In Studio:
  1. Wait for the first player to have a claim. Until Task 9, the first player
     simply joining is enough.
  2. Run every check.
  3. Print `[SelfCheck] PASS <name>` or `[SelfCheck] FAIL <name>: <error>` for
     each, then `[SelfCheck] N/M passed`.
- **Checks registered in this task:**
  - the `worldToCell ∘ cellCFrame` round trip for (0,0,0), (23,19,79) and
    (5,7,11) in slot 1, and (5,7,11) in slot 4
  - 6 slot folders exist
  - exactly one `SellPrompt`
  - 7 `WarmZone` parts

- [ ] **Step 1: Implement** the three modules and uncomment the TownBuilder
  and SelfCheck lines in Main.
- [ ] **Step 2: Run the tests and build.** Expected: `All tests passed`, and
  the build exits 0.
- [ ] **Step 3: Commit** with the message "Build grey-box town, claim shells
  and Studio self-check".

---

## Task 9: Claims — build, save, free

**Files:**
- Create: `src/server/World/BlockFactory.luau`,
  `src/server/Services/ClaimService.luau`
- Modify: `Main.server.luau`

**Interfaces:**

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
  2. Take the first free slot.
  3. Decode `minedBits`.
  4. Remove `FrozenFace` (set its Parent to nil and keep a reference).
  5. Create `Workspace.Claims.Slot<n>`.
  6. Make a part for every index in `Grid.initialExposed`.
  7. Spawn the player at camp, now and on every `CharacterAdded`.
- **`onBeforeSave` and `onBeforeRelease`:** set `data.minedBits` from
  `claim.mined`. `onBeforeRelease` then destroys the folder, restores
  `FrozenFace` and frees the slot.
- **`mineCell`:**
  1. Error if there's no part for that index.
  2. Record the type that was there.
  3. Mark the cell mined and destroy its part.
  4. Make a part for each not-mined, part-less `neighborIndices` entry.
  5. Return the recorded type.
- **`BlockFactory.make`:**
  - A cube of size `blockSize` at `cellCFrame`.
  - `Anchored = true`, `CastShadow = false`.
  - Material and colour from `Theme.Cells`.
  - Attributes `Slot`, `Cell` and `CellType`.
  - `Name = tostring(index)`, parented to `claim.folder`.
- **Self-checks** (they don't change the claim):
  - the player has a claim
  - the part count equals the size of `initialExposed(mined)`
  - every part has `Slot`, `Cell` and `CellType`
  - the player's `FrozenFace` is gone and the other five are present
  - `MinedCodec` round-trips the live `claim.mined`
  - `locate(campSpawn.Position)` is nil (the camp is outside the grid)

- [ ] **Step 1: Implement** both modules and uncomment the ClaimService line.
- [ ] **Step 2: Run the tests and build.**
- [ ] **Step 3: Commit** with the message "Build, save and free player claims".

---

## Task 10: Mining, end to end

**Files:**
- Create: `src/server/Services/EconomyService.luau` (`start`, `addOre` and
  `refreshAttributes` only), `MiningService.luau`
- Create: `src/client/Controllers/MiningController.luau`,
  `EffectsController.luau`
- Modify: both `Main` scripts.

**Interfaces:**
- **EconomyService:**
  - `start()` sets the player attributes `Coins`, `PackCount` and
    `PackCapacity` when each player loads.
  - `addOre(player, oreId, count): number`.
  - `refreshAttributes(player)`.
  - Capacity is `Config.Pack.baseCapacity`.
- **Remotes:**
  - `MineHit` (client → server): `(slot: number, index: number)`.
  - `BlockBroken` (server → all clients):
    `(position: Vector3, cellType: number, collected: boolean, miner: Player)`.
- **`MiningService.checkHit(player, slot, index, now: number): (boolean, string?)`**
  doesn't change anything. It returns false with a reason on the first failed
  rule:
  1. `slot` and `index` are integers.
  2. The claim at `slot` exists and is owned by `player`.
  3. `claim.parts[index]` exists.
  4. The root part is within `reachBlocks·blockSize + reachToleranceStuds`
     studs of the block.
  5. `now − lastAcceptedHit[player] >= swingInterval × 0.8`.
- **`MiningService.start()`:** on `MineHit`, call `checkHit(…, os.clock())`
  and silently ignore failures. When a hit is accepted:
  1. Record the time.
  2. Count hits per part, in a weak-keyed table.
  3. Work out `fraction = hits / hitsToBreak(type, z, 1, false)`.
  4. Shrink the part to `blockSize × (1 − crackShrink × fraction)` and lerp
     its colour 40% × fraction toward white.
- **When hits reach the required number:**
  1. Look up `oreId = Mining.oreOf(type)`.
  2. Set `collected = oreId ~= nil and addOre(player, oreId, 1) == 1`.
  3. Call `mineCell`.
  4. Fire `BlockBroken`.
- **`MiningController.start()`:**
  - **PC:** hold the left mouse button to fire `MineHit` every
    `swingInterval`, with the ray from
    `camera:ViewportPointToRay(UserInputService:GetMouseLocation())`.
  - **Touch:**
    - A touch moving more than `touchDragPixels` is a camera drag and never
      mines.
    - A touch held still for `touchHoldSeconds` mines at that point, with the
      ray from `camera:ScreenPointToRay(pos.X, pos.Y)`.
    - Ignore `gameProcessedEvent`.
  - **Both:**
    - Use `RaycastParams` set to Include `{ Workspace.Claims }`.
    - Only target parts that have `Cell` and are within `reachBlocks·blockSize`.
    - Show a `SelectionBox` on the target.
- **`EffectsController.start()`:** on `BlockBroken`, burst 12 particles in
  `Theme.Cells[cellType].color`. Play `Theme.Sounds.pop` unless it's empty.
- **Self-checks** (Review Focus 2). Each calls `checkHit` with
  `now = os.clock() + 10` unless stated, and expects **false**:
  - `("x", {})`
  - `(1.5, 1)`
  - another slot
  - a hidden index: `Grid.index(dims, 11,0,40)`
  - the exposed face block farthest from the player
  - a second call at the same `now` as an accepted hit, using a nearby face
    block. This needs the player standing at camp, which they do at spawn.

  It also expects **true** for the nearest exposed face block.

- [ ] **Step 1: Implement** all four modules and uncomment their lines.
- [ ] **Step 2: Run the tests and build.**
- [ ] **Step 3: Commit and upload.** Commit with the message "Add mining with
  server checks and touch controls", then run `scripts/upload.sh`.

**Checkpoint CP1 (owner):** reopen the place, press Play, and then:
1. Output ends with `[SelfCheck] N/N passed`. Send a screenshot.
2. **PC mining:** hold click on a face block. It shrinks over 3 swings and pops.
   Mine the dark block at the bottom centre (the tutorial ore), then dig a
   tunnel 1 wide and 2 tall. You can walk through it and jump up a 1-block
   step.
3. **Phone:** in **Test → Device**, pick a phone. Tap and hold a block: it
   mines. Drag across a block: only the camera turns.
4. **Saving:** dig a hole, press Stop, then Play. The hole is still there.
5. **Quick exit:** press Play and then Stop within about 1 second. There
   should be no red errors.

---

## Task 11: HUD, selling, dev panel

**Files:**
- Modify: `EconomyService.luau` (add `sellAll` and hook up the `SellPrompt`)
- Create: `src/client/Controllers/HudController.luau`
- Create: `src/server/Dev/DevService.luau`,
  `src/client/Controllers/DevPanel.luau`
- Modify: both `Main` scripts.

**Interfaces:**
- `EconomyService.sellAll(player): SellSummary`.
  1. Uses `Pack.sellSummary`.
  2. Adds the total to coins.
  3. Clears the pack and refreshes the attributes.
  4. Fires `SoldOre` to that player with the summary, including when the
     total is 0.
- **HUD** (`ScreenGui` named `HUD`):
  - **Top left:** a Warmth bar (wired up in T12) and the pack meter
    `PackCount / PackCapacity`.
  - **Top right:** Coins (counts up over 0.5 s when it changes) and Depth.
  - **Bottom centre:** "Pack full — head home", whenever
    `PackCount >= PackCapacity`.
  - **Sell tally:** on `SoldOre`, one line per ore (for example
    "Frostcopper ×12   60") and a "Total 120" line for 3 s. A total of 0 shows
    "Nothing to sell yet".
  - Scale sizing with a minimum text size of 14 px.
- **`DevService.start()`:** does nothing outside Studio. In Studio it handles
  `DevAction(action: string)` from that player:
  - `"FillPack"` tops Frostcopper up to capacity.
  - `"EmptyPack"` clears the pack.
  - `"AddCoins"` adds 500 coins.
- **`DevPanel.start()`:** in Studio only, a small "DEV" panel at the bottom
  left with one button per action.

- [ ] **Step 1: Implement** everything and uncomment the lines.
- [ ] **Step 2: Run the tests and build.**
- [ ] **Step 3: Commit** with the message "Add HUD, selling and Studio dev
  panel".

---

## Task 12: Warmth and blacking out

**Files:**
- Create: `src/server/Services/WarmthService.luau`
- Modify: `EconomyService.luau` (add `applyBlackoutLoss`), `HudController.luau`,
  `DevService.luau`, `DevPanel.luau`, `Main.server.luau`

**Interfaces:**
- `EconomyService.applyBlackoutLoss(player): {[string]: number}` uses
  `Pack.blackoutLoss` with `blackoutLoseFraction`, then refreshes attributes.
- `WarmthService.isWarm(position: Vector3): boolean`. True if the position is
  inside any part tagged `WarmZone`:
  - `Block` parts: an object-space box test.
  - `Cylinder` parts (axis X): `|rel.X| ≤ size.X/2` and
    `√(rel.Y² + rel.Z²) ≤ size.Y/2`.
- `WarmthService.start()`:
  - Keeps each player's warmth in memory, starting at `max` on every spawn.
  - Every `tickSeconds`, for each player with a character:
    1. **Where?** `claim, z = ClaimService.locate(pos)`. The multiplier is that
       band's `drain` inside a claim, otherwise 1.0.
    2. Update warmth with `Warmth.step(…, Warmth.drainPerSecond(mult, 1, Config), Config)`.
    3. Set the player attributes `Warmth` (rounded to 0.1) and `Depth` (z, or
       0 outside a claim).
    4. If warmth reaches 0, black out.
- `WarmthService.setWarmth(player, value)` is used by the dev panel.
- `WarmthService.blackout(player)`:
  1. `lost = applyBlackoutLoss(player)`.
  2. `spawnAtCamp(player)`.
  3. Set warmth to max.
  4. `BlackedOut:FireClient(player, lost)`.
- **Dying** (*decision*, Review Focus 4): on `Humanoid.Died`, if the position
  isn't warm, call `applyBlackoutLoss` and fire `BlackedOut`.
- **HUD additions:**
  - The warmth bar fill is `Warmth / 100`, tweened over `tickSeconds`.
  - A frost overlay fades from transparency 1 at 25% to 0.55 at 0.
  - `Theme.Sounds.warning` plays once each time warmth crosses below 25%.
  - **On `BlackedOut`:**
    1. Fade to black over 0.4 s and hold for 0.8 s.
    2. Show "You blacked out — half your pack was lost."
    3. Fade back over 0.6 s.
  - The depth label reads "Depth 12".
- **Dev panel:** add a `"Warmth10"` button, which sets warmth to 10.
- **Self-checks:**
  - `isWarm` is true at the town centre (0, 3, 0)
  - `isWarm` is true at the player's camp spawn
  - `isWarm` is false at the centre of cell (11, 1, 10) in the player's claim

- [ ] **Step 1: Implement it.**
- [ ] **Step 2: Run the tests and build.**
- [ ] **Step 3: Commit and upload.** Commit with the message "Add warmth,
  depth and blackout", then run `scripts/upload.sh`.

**Checkpoint CP2 (owner):** reopen the place, press Play, and then:
1. Output shows `[SelfCheck] N/N passed`.
2. **Selling:** mine ore and watch the pack meter count up. Sell at the hearth:
   the tally shows and the coins count up. Press Stop, then Play: your coins
   are still there.
3. **Full pack:** press **DEV → Fill pack**. "Pack full — head home" appears.
   Mine an ore block: it breaks and the pack stays full. Sell: the message
   disappears.
4. **Warmth:** dig more than 3 blocks in. Warmth drains. At 25 or below, frost
   appears.
5. **Blackout:**
   1. Mine a few ore.
   2. Press **DEV → Warmth 10%** and stay in the tunnel.
   3. The screen fades, you wake at camp, and the ore count is halved
      (rounded down).
6. **Resets:** reset your character from the Roblox menu.
   - **Deep in the tunnel:** your pack halves.
   - **At camp:** nothing is lost.
7. **Phone:** in the phone emulator, the HUD is readable and nothing overlaps
   Roblox's buttons.

Send screenshots and anything that felt off.

---

## Task 13: Milestone — "The Loop" is done

- [ ] **Step 1: Claude reviews the whole branch** (server authority, the
  Review Focus items, the tests, the build), fixes anything found, and
  uploads.
- [ ] **Step 2: Checkpoint CP3 (owner).**
  1. **Done when** (spec §12, step 1): mine, run low on warmth, sell, press
     Stop, then Play. Coins, pack, ore layout and tunnels are all intact.
  2. **Two players:** in **Test → Clients and Servers**, start 2 players.
     - Each gets a different slot.
     - Player 2 can't mine player 1's blocks.
     - Close player 1's window: their slot returns to a frozen face, with no
       red errors.
  3. **Performance:** dig for about 10 minutes. The phone emulator should still
     feel smooth.
  4. **Your verdict:** is the loop fun? What would you change? Your answers
     feed the build step 2 plan.
- [ ] **Step 3: Commit and push** with the message "Finish build step 1: the
  loop". Claude then writes the plan for build step 2.

---

## Roadmap: build steps 2 and 3

Each step gets its own detailed plan, written after the previous one is
playable.

**Step 2 — Heat and machines (art starts here):**
- Set up the "frosted diorama" style in ForgeGUI. Connecting ForgeGUI to
  Roblox is a one-time owner step.
- Workbench and upgrade tracks, with the level-3 forks.
- Heaters, with placement mode, warm spheres, limits and the free first
  heater.
- The thaw look, faster mining when thawed, and the wall-face glow.
- The Supply Cabin landmark.
- Augers and hoppers.

**Step 3 — Ready to publish:**
- Visiting rules and owner signs.
- Tutorial quests and the guide trail.
- Leaderboards, Warm Welcome and badges.
- Cold and warm atmosphere, sounds, the ore icon flying to your pack, and a
  visible pickaxe with a swing animation.
- Phone polish and performance.
- Publishing checklist.
