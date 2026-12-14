# Hearthfront — Design (first version)

*Working title. Date: 2026-12-11. Status: complete draft, waiting for owner approval.*

---

## 1. Intent

Hearthfront is an original Roblox mining game. Two Steam games (Mining Mechs
and Far Mining) were used only as high-level inspiration for the feeling of
**explore → collect → return → upgrade → automate → grow**. Nothing is copied
from them (see Anti-goals).

**The fantasy:** you arrive at a frozen crater with a small iron stove.
Everything valuable is locked in a towering glacier wall. You tunnel into the
ice for ore, and every heater you build pushes warmth deeper, until your cold
little claim becomes a glowing, busy operation that everyone in the server can
see from town.

**The hook:** warmth is both your clock and your claim.

- Outside a warm zone your **Warmth** drains. That is what forces the
  "push deeper or head home?" decision.
- **Heaters** create warm zones. Inside them you are safe, the ice thaws
  (and mines faster), and **machines only run in warmth**. So automation is
  how you take ground, not just idle income.
- Progress is visible from across the map: your warm tunnels glow amber
  through the face of the glacier.

### Why the owner is making it

The owner's goals:

1. **Publish it and grow a player base.**
2. **Earn Robux eventually.**

They first also picked learning Studio and Luau, then made clear they don't
want to write code. **Claude writes all the code.** The owner shapes the
design, answers questions and playtests.

What that means for this design:

- Mobile first (most Roblox players are on phones): tap to mine, big touch
  targets, light on low-end devices.
- The first five minutes must hook. Targets: first ore within 10 s, first sale
  within 2 min, first upgrade by minute 3, first heater by minute 10.
- Fun first, money later. The first version sells nothing, but nothing in it
  should need rewriting when paid items are added.
- Small, commented files with one job each, and every tweakable number in one
  settings file, so the owner can ask for a change ("make heaters cheaper") and
  it touches one line.

### What success looks like for this version

- Published on Roblox, playable on phone and PC.
- A brand-new player finishes the tutorial in about 10 minutes without
  outside help and understands the whole loop.
- Average player reaches the back of their claim (the Ancient Ice) in roughly
  **2–3 hours** of play (*builder's starting target; tune in playtests*).
- The owner never has to touch code to playtest, and every new version reaches
  their Studio without manual steps.

---

## 2. Goals, non-goals, anti-goals

### Goals (this version)

- Personal mining in a destructible block wall, with three ores.
- Warmth bar with a gentle fail (black out, keep half your pack).
- Sell at the shared Hearth in town.
- Upgrades on three tracks (Pick, Pack, Coat), each with one **branching
  choice**.
- Heaters (warm zones + visible thaw) and Augers (automation that only runs
  in warmth).
- One landmark per claim: the frozen **Supply Cabin**, which unlocks Augers
  and the upper upgrade levels.
- Six players per server, each with their own saved **claim** (a section of
  the glacier wall) around a shared town.
- Tutorial built from the starter quests, with a guide trail.
- Three global leaderboards and a **Warm Welcome** button on every claim.
- Roblox badges for key milestones.
- Saving that cannot lose or duplicate progress.

### Non-goals (later updates, not this version)

- Anything sold for Robux (game passes, developer products, cosmetics).
- Mining in someone else's claim (co-op help).
- Long Winter (rebirth), cold snaps, frozen creatures, sled lines,
  heater fuel upkeep, offline earnings, trading, daily rewards, codes,
  group rewards.
- More than one landmark, more than three ores, story beyond the cabin.
- More camp buildings with their own upgrade tracks.
- Console/gamepad tuning (must not be blocked, but not polished).

### Anti-goals (would make this a failure even if it works)

- **Copying the references:** no mechs or vehicles, no surface shop with a
  sales receipt, no pipelines through tunnels, no ships/asteroids/orbital
  drills, no node-map upgrade screen, no "distress signal" story. Original
  names, art, UI and world only.
- **Pay-to-win** (later monetization must be cosmetic or convenience).
- **Walls of tutorial text.** One short hint at a time.
- **Harsh loss.** Never lose upgrades, machines or coins; blacking out only
  costs half of what you are carrying.
- **Lag on phones.**
- **Empty grind:** a stretch of digging with nothing new to see or decide.

---

## 3. Constraints

- **Platform:** Roblox Studio, Luau, starting from a blank project.
  - The code lives in this Git repo.
  - Claude builds the place file from it with **Rojo** and **uploads it
    automatically** to the owner's experience through Roblox Open Cloud.
  - The owner opens the place in Studio only to playtest. Anything changed by
    hand in Studio is overwritten by the next upload, so changes are requested
    from Claude instead.
- **Server authority:** the server decides what gets mined, what anyone
  earns, and where things are placed. The client only asks and displays.
  (Required because the game will later sell things.)
- **Server size:** 6 players (one claim each).
- **Performance:** must run on low-end phones. Only exposed blocks exist as
  parts; `StreamingEnabled` on.
- **Saving:** Roblox DataStores through **ProfileStore** (widely used free
  library with session locking, so progress isn't lost or duplicated when
  players hop servers).
- **Code style:** small modules with comments explaining *why*. One `Config`
  module holds every tunable number and badge ID; one `Theme` module holds
  colours, materials and sound IDs.
- **Originality:** see Anti-goals.

---

## 4. Approaches considered

Decisions made with the owner, the options weighed, and why.

### 4.1 Concept — **chosen: Hearthfront**

| Option | Trade-off |
|---|---|
| **Hearthfront** (frozen wall, warmth as clock and territory) ✅ | One mechanic carries return decision, automation purpose, and visible growth. Cheapest to make look good (blocks, light, fog). |
| Burrow Crew (creatures as automation) | Strong Roblox appeal, but art-heavy (animated creatures) and lands in the crowded pet-sim space. Its best idea (creatures frozen in ice becoming helpers) is parked for a later update. |
| The Long Bore (moving drill-train base) | Most novel, but players on moving vehicles is fiddly in Roblox physics. |

### 4.2 How players share a server — **chosen: side-by-side claims**

| Option | Trade-off |
|---|---|
| **Side-by-side claims around a shared town** ✅ | Proven tycoon/plot pattern, simplest to save, players see each other's progress (social pull, and makes visible cosmetics worth buying later). |
| Private glacier per player, friends join | Personal, but one server per world is harder to build and players rarely meet strangers. |
| One shared glacier per server | Most social, but the thaw resets when the server closes, which breaks "my camp grows." |

### 4.3 Which way you dig — **chosen: into a glacier wall**

| Option | Trade-off |
|---|---|
| **Into a wall ringing the town** ✅ | Your warm tunnels glow through the ice face, so the wall is a public scoreboard. Mostly level tunnels: easy on phones. |
| Down into the ground | Familiar, but progress is hidden underground and climbing back up needs ladders/lifts. |

### 4.4 How the ice wall is built — **chosen: block grid, only visible blocks exist**

| Option | Trade-off |
|---|---|
| **3D grid as data; only blocks touching air are real parts** ✅ | Precise "tunnel anywhere" mining, per-block thaw and ore, tiny saves, huge walls stay light. Most code, but a well-known pattern and a strong lesson in separating data from visuals. |
| Roblox smooth terrain | Natural caves, cheap rendering; but blobby mining, ore must be separate objects, awkward to save, fits low-poly style less. |
| Handmade caves with respawning ore rocks | Least code; but no free digging and heaters only in set spots, which guts the hook. |

---

## 5. The world

### 5.1 Layout

```
                 glacier wall (6 claims in a ring)
          ┌──────┬──────┬──────┬──────┬──────┬──────┐
          │ C1   │ C2   │ C3   │ C4   │ C5   │ C6   │   ← each claim is a
          └──┬───┴──┬───┴──┬───┴──┬───┴──┬───┴──┬───┘     slice of the wall,
             │camp  │camp  │camp  │camp  │camp  │camp     facing the centre
             ╲      ╲      │      │      ╱      ╱
               ╲      ╲    │      │    ╱      ╱
                    ┌──────────────────┐
                    │   TOWN (crater)  │
                    │  Great Hearth    │
                    │  Leaderboards ×3 │
                    │  Spawn           │
                    └──────────────────┘
```

(Drawn flat; in the game the six claims form a ring around the crater.)

- **Town (shared, always warm):** the **Great Hearth** (sells bars), three
  leaderboards, spawn point.
  - Built (hub pass): a board floats above the Great Hearth, readable from
    every camp: "Great Hearth" and the loop in four steps (mine ore in your
    glacier; smelt it at your camp's Forge; sell bars here; upgrade at your
    camp's Workbench).
  - A packed path runs from the Hearth to each camp and ends at a wooden gate
    sign naming the camp's owner ("Sam's camp", or "Free camp"). You walk
    under it into the camp.
  - The upgrades stay at each camp's Workbench (the owner's earlier call). The
    way through is: mine, load the Forge at camp, walk the path to sell at the
    Hearth, walk back and buy at the Workbench on the way to the face.
  - Leaderboards aren't built yet.
- **Claim camp (one per claim, warm):** a small ledge in front of each wall
  section with the owner's **Stove** (a permanent warm zone reaching a few
  blocks into the wall), the **Forge** (smelts ore into bars, §6.4), the
  **Workbench** (upgrades and building), the owner's name sign, and the
  **Warm Welcome** button.
- **Claim wall:** the owner's block grid. Claims are separated by unbreakable
  rock so tunnels can't cross into a neighbour's claim.

### 5.2 The claim grid

- Axes: **x** = width, **y** = height, **z** = depth into the wall
  (z = 0 is the outer face). "Depth" in the UI and leaderboards = z.
- Starting size (*Config; builder may tune*): 24 wide × 20 tall × 80 deep.
- Block size is a Config value (*suggested start: 6 studs*). Hard rules: a
  player must be able to walk through a tunnel 1 block wide × 2 tall and get up
  a 1-block step by jumping.
- Edges of the grid (sides, floor, top) are unbreakable.

### 5.3 Depth bands

Starting values; all in Config.

| Band | Depth (z) | Ice | Ore mix | Warmth drain |
|---|---|---|---|---|
| Snowpack | 0–24 | soft | Frostcopper common, Glimmerite rare, Emberstone very rare | ×1.0 |
| Blue Ice | 25–49 | hard | Glimmerite common, Emberstone uncommon | ×1.6 |
| Deep Ice | 50–79 | very hard | Emberstone common, Glimmerite common | ×2.5 |
| Ancient Ice | 80 | unbreakable in this version | — | — |

- **Ancient Ice** is a teaser: through it, a huge dark silhouette (something
  with eyes) is visible. Future updates break through.
- Bands look different (snowy white → deep blue → dark navy) so moving between
  them is felt.
- **Depth rewards** (exploration pass, owner's call): the first time you mine
  into Blue Ice and into Deep Ice you get a **free carried heater** for the
  colder ice ahead ("You reached Blue Ice! Here's a free heater for the cold
  ahead."). At the 8-heater limit (placed plus carried) you get 150 coins
  instead (*Config.Milestones*). Each band is rewarded once; a save that was
  already deep before this pass gets its rewards when it next loads.

### 5.4 Ore and generation

| Ore | Sells for (start) | Notes |
|---|---|---|
| Frostcopper | 5 | Common early ore |
| Glimmerite | 20 | Sparkly, uncommon early |
| Emberstone | 60 | Best price **and** needed to build heaters and augers: sell it or push deeper? |

- Each claim gets a **seed** the first time its owner plays; it's saved. A
  block's type is a pure function of (seed, x, y, z), so the layout never has to
  be saved, only which blocks are gone.
- Ore comes in small clusters (veins), not lone blocks.
- **Tutorial guarantee:** at least 6 Frostcopper within the first 3 blocks of
  the face, reachable from the camp.
- Ore blocks are a little harder than the ice around them.

### 5.5 The Supply Cabin (landmark)

Built in the exploration pass (owner's calls: levels 4–5 plus coins, and the
depth rewards in §5.3).

- A cabin in every claim at the same spot: cells x 10–13, y 0–2, z 20–22
  (*Config.Cabin*), so on the floor, at the end of Snowpack, straight in from
  the camp. It's built from its own grid cells: 4 × 3 × 3 wooden blocks that
  can't be mined, with a door and a lamp on the side facing the camp. Digging
  next to it shows its walls like any other block.
- It starts **frozen**: frosted wood, a frosted door, the lamp dark. A sign
  over the door ("Supply Cabin / Frozen. Place a heater nearby to thaw it.")
  shows through the ice once you're within about 8 blocks.
- **Thawing it:** place one of your heaters so its warmth (5 blocks) reaches
  any of the cabin's cells. The first heater is free, so any player who digs
  about 15 blocks in can thaw it. The walls turn to warm wood, the lamp
  lights, and it stays thawed even if the heater is picked up again.
- **Searching it:** a "Search" prompt (hold 1 second) reaches from every
  side. Only the owner can search their own cabin. Searching pays **250
  coins** once and opens upgrade **levels 4 and 5** on all tracks (§6.7).
- **Finding it:** the Workbench has a line about it ("Supply Cabin (depth
  20): frozen. Thaw it with a heater, then search it to open levels 4 and
  5."). Out of town, a HUD marker shows it once you've dug to depth 10 or
  your goal needs it ("Supply Cabin"), and while it's thawed ("Search the
  cabin").
- Swinging at it says "That's the Supply Cabin. It can't be mined."
- The "Thawed the Cabin" badge is awarded when it thaws.
- Not in this pass: Augers (not built yet). When they are, the cabin is the
  natural place to unlock them.
- Older saves that had dug through those cells get the cabin back (any heater
  that stood there goes back to the player's stock).

---

## 6. Playing the game

### 6.1 Controls

| | PC | Phone/tablet | Gamepad |
|---|---|---|---|
| Move/camera | Roblox default | Roblox default thumbstick | Roblox default sticks |
| Mine | Click and hold on a block | Tap and hold on a block | Aim with the camera (a dot marks the centre) and hold R2 |
| Interact (sell, workbench, hopper, cabin, welcome) | Roblox ProximityPrompts (E) | ProximityPrompts (tap) | ProximityPrompts (X) |
| Place heater | Heater button, or H | Heater button | Heater button, or Y |
| Workbench screen | Click; X closes | Tap; X closes | Opens with the first Buy selected; B closes |
| Place auger (later) | Build button → ghost preview snaps to grid → click to confirm | Build button → tap a cell → Confirm button | — |

Gamepad support was added in the hub pass: before it, a gamepad couldn't
mine at all.

- Players use their own Roblox avatar with the default R15 rig (*designer's
  call: avatars matter to Roblox players*). Tunnel and block sizes must suit it.
  The place file forces R15 (`StarterPlayer.GameSettingsAvatar`), so every
  avatar can play the custom animations. The blocky miner in the animation
  previews is only a stand-in to animate on, not a character players get.
- On phones, a **tap-and-hold without moving** mines; a **drag** still turns the
  camera. The two must never be confused.
- The pickaxe is always in hand; no tool switching.
- Mining reach: a few blocks from the character (*Config*).
- Holding keeps swinging, about 2.7 swings a second (*owner's call after the
  first swing preview: slower, weightier swings; each hit does 1.5x the damage
  so blocks break about as fast as before*). Each hit shows a crack stage; the
  final hit bursts the block with a pop sound, ice chips, and (for ore) an ore
  icon flying to the pack meter.

### 6.2 HUD (always visible)

- **Warmth bar** (frost creeps in from screen edges when low), with a line
  above it: where you're warm ("Warm: camp", "Warm: heater", "Warm: town") or
  how long the cold allows at the current drain ("Cold: 1m 05s left")
- **Pack meter** (e.g. 14 / 20): amber from 80%, red when full, with a count
  of each ore under it
- **Coins**, **bars carried** (and what they're worth), **what the Forge is
  doing** (smelting, time left, bars ready)
- **Depth**
- **Heater button** (right side): places a heater where you stand. Where a
  heater can't go, the button dims and says why ("Stand in your tunnel",
  "Needs solid ground", "Already a heater here"); the server re-checks the
  spot a few times a second
- **Messages** from the server at the top centre (what just happened, what to
  do next), and a one-line **mining hint** while a swing can't work
- **Markers** in the world over your Forge (pack full, or bars ready) and the
  Great Hearth (bars to sell), hidden once you're close. In town, a marker
  over **your camp** shows the way back, and how many upgrades you could buy
  there ("Your camp: 2 upgrades to buy"). Out of town, a marker on your
  **Supply Cabin** once it matters (§5.5).
- **Prompts that say what they'll do** (each player sees their own text): the
  Great Hearth "Sell 5 bars (120 coins)" or "Nothing to sell yet"; your Forge
  "Collect 3 bars, load 12 ore", "Load 5 ore" (only what fits), "Forge full";
  your Workbench "Upgrade (2 affordable)". Other players' Forges and
  Workbenches keep their plain text.
- **Purchase feedback:** a bought level flashes its Workbench row green, as
  well as the message at the top.
- **Build** button (for now: the heater button below; augers will join it)
- **Tutorial hint** (one line, only while the tutorial is active)

All touch targets sized for phones. Exact layout is the builder's call; it
must not look like either reference game's UI.

### 6.3 Warmth

- Max 100. Drains each second you're outside any warm zone. Drain rate depends
  on the band you're in and your Coat level.
- Inside a warm zone it refills quickly.
- **Warm zones:** the town, every claim camp, and every heater's radius, in
  **any** claim (visiting a neighbour's warm tunnels keeps you warm too).
- At 25%: frost on screen edges, a warning sound, and one message ("Getting
  cold! Head back to camp or a heater."). The message comes once each time
  warmth drops into the warning band, not every second.
- At 0: **black out**. Screen fades, you wake at your camp, and you lose half
  of each ore in your pack (rounded down). Nothing else is lost.
- The server owns the real Warmth value (it causes a loss). The client shows a
  smoothed copy.
- **Feel:** in the cold the screen shifts foggy and blue; in warmth, clear and
  amber (client-side colour and fog changes). Built: a colour grade and haze
  on the client that ease over about a second. Any warm zone gives the warm
  look; in the cold it gets bluer and hazier band by band (Snowpack, Blue Ice,
  then the deepest band). The numbers live in `Theme.Mood`.
- **Built:** the server publishes which warm zone you're in (`WarmZone`) and
  the drain per second (`WarmthDrain`), so the HUD can explain the cold
  without guessing. Where warm zones overlap (each camp sits inside the town's
  warmth), the most specific names where you are: camp, then town, then
  heater (fixed in the hub pass; before it, a camp could read "Warm: town").

### 6.4 Pack, the Forge and selling

The loop is **mine → smelt at your camp Forge → sell bars at the Great
Hearth**. (Owner's call: ore must be smelted before it sells.)

- The pack holds a number of ore (start: 20).
- When full, blocks still break but ore isn't collected. The pack meter turns
  red, a banner says "Pack full. Load your Forge at camp.", and aiming at ore
  outlines it amber with "Pack full. This ore will be lost."
- Breaking ore pops up "+1 Frostcopper" (or "Pack full: Frostcopper lost").
- **The Forge (one per camp).** Its one prompt, "Use Forge", first collects any
  finished bars, then loads ore from your pack, rarest first, until the Forge
  holds 40. Each ore smelts into **one bar** in **2 seconds**, rarest first.
  Smelting runs while you're in the server, even away from camp; it pauses
  while you're offline and carries on when you rejoin. Only the owner can use
  a camp's Forge. A sign over it shows whose it is and what it's doing.
- **Bars** are worth what the ore was (Frostcopper 5, Glimmerite 20,
  Emberstone 60), so the Forge adds a step and a wait, not a price change.
  You can carry any number of bars, and blacking out never loses them (only
  pack ore is at risk).
- **Selling:** at the Great Hearth, "Sell bars" sells every bar you carry.
  Coins count up, with a short tally of what sold. (Deliberately not a paper
  receipt.) With no bars, it says why: "Smelt your ore at your camp Forge
  first." if you're carrying ore.
- Your pack, bars and the Forge's contents are saved when you leave.
- Numbers live in `Config.Forge`; the rules in `Logic/Forge.luau`.
- Later (build step 2): Forge upgrades are a likely Workbench track (faster
  smelting, more room).

### 6.5 Heaters and the thaw

- **Cost:** coins + Emberstone **bars** (start: 150 coins + 3 Emberstone
  bars; owner's call: bars, so the Forge feeds building too).
  **The first heater is free** (tutorial gift).
- **Placing:** the HUD's heater button puts one in the cell you're standing
  in. It must be an empty (mined-out) cell inside **your own** claim with a
  solid block or the floor beneath it. The button shows what it will cost
  (free, carried, or the price); if it can't go there, a message says why.
- **Warm radius:** a sphere of a few blocks (start: 5).
- **Thaw:** every block inside a warm radius switches from its ice look to wet
  dark stone with amber light, **and mines faster** (start: 40% fewer hits).
- Heaters can be picked up and moved for free (no regret): a heater's "Pick
  up" prompt returns it to you as a **carried** heater, and the next one you
  place uses it before anything is bought.
- **Limit:** a maximum number of heaters per claim (start: 8), placed plus
  carried, to protect performance.
- Thawed ice looks like wet dark stone; ore keeps its own colour so you can
  still see it. Heaters don't block tunnels (you can walk through them).
- **Wall-face glow:** the outer face of the claim glows amber in front of
  warm areas behind it, so the town sees each operation grow. The technique
  (tinting face blocks, lights behind slightly see-through ice, or similar) is
  the builder's call. It must read clearly from town and run well on phones.
  Built: ice blocks on the outer face within a heater's radius of it (measured
  across the face, however deep the heater is) switch to a dim amber Neon.
  No extra lights or see-through parts, so it costs nothing on phones. Thawed
  ice wins over glow; ore keeps its colour.

### 6.6 Augers (automation)

- Unlocked by the Supply Cabin.
- **Cost:** start 300 coins + 5 Emberstone. Limit per claim (start: 6).
- Placed like heaters, but **only works inside a warm zone**. If no warmth
  reaches it, it frosts over and stops.
- **What it does:** every few seconds it bores small cores out of the **ore
  blocks touching it** (up to 6 neighbours) **without destroying them**, adding
  that ore to its **hopper**. More ore around it = more output. This makes
  placement a real decision: dig next to a vein, warm it, set an auger.
- **Hopper:** holds a set amount (start: 30). Walk up and interact to
  empty it into your pack (respects pack space). Full hopper = auger pauses.
- Augers only run while the owner is in the server (offline earnings is a
  later idea).

### 6.7 Upgrades (at your Workbench)

Four tracks, five levels each: the three below plus **Forge** (owner's call),
which smelts faster and holds more: 2 / 1.6 / 1.3 / 1 / 0.75 seconds per ore,
holding 40 / 60 / 90 / 130 / 180 ore (always two full packs). Levels 4–5
unlock when you search the Supply Cabin (§5.5, exploration pass). Until then
their Buy button says "Needs cabin" and can't be the goal. Levels already
bought before this pass are kept.
At **level 3** the Pick, Pack and Coat tracks fork into a choice of two (the
Forge doesn't fork). Your choice can be swapped for free at the Workbench
(encourages experimenting).

| Track | Levels | Fork at level 3 (pick one) |
|---|---|---|
| **Pick** — fewer hits per block | 1–5 | **Wide Swing:** each hit also chips the blocks beside the target · **Ice Breaker:** much faster on hard ice |
| **Pack** — carry more ore | 1–5 | **Big Pack:** +50% capacity · **Ore Sense:** ore within a few blocks glows through the ice |
| **Coat** — slower Warmth drain | 1–5 | **Thick Coat:** even slower drain · **Second Wind:** once per trip, Warmth refills 30% when it would hit zero (a "trip" resets whenever you enter your camp or town) |

- **Ore Sense** needs to show ore that isn't a part yet. The client works out
  nearby hidden ore from the shared world-generation code and draws small
  markers. *Designer's call:* this means a cheater could see ore through walls.
  That's acceptable because there's no player-versus-player competition for ore.
- Costs: every track starts at level 1; levels 2 / 3 / 4 / 5 cost
  50 / 150 / 400 / 1,000 coins (*Config*). (The first draft listed five
  prices for four purchases; 2,500 was dropped.)
- Effects: Pick damage 1.5 / 2.5 / 3 / 5 / 6 per swing (levels 2 and 4 were
  nudged from 2.25 and 4.5 in the progression pass, owner's call, so every
  level saves swings in Snowpack or Blue Ice; a block always takes a whole
  number of swings); Pack holds
  20 / 30 / 45 / 65 / 90; Coat drains 12% slower per level.
  Wide Swing chips the blocks either side of the target; Ice Breaker does 50%
  more damage in Blue Ice and Deep Ice; Big Pack holds 50% more; Ore Sense
  shows hidden ore within 3 blocks as glowing dots; Thick Coat drains a
  further 25% slower; Second Wind refills 30 warmth once per trip.
- The Workbench opens a screen with one row per track (level, what the next
  level does, Buy button with the price) and the fork choices. Buying only
  works at your own Workbench.
- **What each purchase means** (progression pass): under the numbers, each
  row says what the next level changes in play, for the bands that matter to
  you (the deepest band you've mined in, and the next one):
  - Pick: swings saved, e.g. "Swings: Snowpack ore 4 → 2 · Blue Ice 4 → 3,
    ore 6 → 4".
  - Coat: how long a full warmth bar lasts, e.g. "Full bar lasts: Snowpack
    50s → 57s · Blue Ice 32s → 36s".
  - Pack: "Carry 10 more ore each trip". Forge: "A full pack smelts in 40s →
    32s".
  Unaffordable Buy buttons also say how many more coins you need.
- **Your next goal** (progression pass, owner's call): the HUD shows the
  upgrade you're saving for under the coins, with a progress bar ("Next: Coat
  level 2 · 32/50", or "ready to buy"). By default it's the cheapest next
  level; ties go Pick, Coat, Pack, Forge (Coat before Pack because early trips
  end in the cold before the pack fills). "Set as goal" on a Workbench row pins
  that track instead (tap again to clear); the goal's row is outlined. After a
  sale, the tally ends with how close the goal is ("18 more coins for Pick
  level 3."). The pin is saved. The goal skips levels that wait for the Supply
  Cabin; when only those are left it reads "Next: thaw the Supply Cabin (depth
  20)", and its bar fills as you dig toward it ("Next: search the Supply
  Cabin" once thawed).
- **Pacing check** (progression pass, measured over 5 seeds with the real
  world generation): about 12% of Snowpack and Blue Ice blocks are ore, and
  19% of Deep Ice. Mining only, that's roughly 57 coins a minute in Snowpack
  at Pick 1, 130–170 in Blue Ice at Pick 2–3, and 235–390 in Deep Ice at Pick
  3–5. So level 2s take about a minute each, level 3s a few minutes, and the
  1,000-coin level 5s several minutes in Deep Ice. Costs and ore prices were
  not changed.
- The Workbench also has a **Build** section (heater now, auger later) that
  shows costs and limits. Heaters are placed with the HUD button, not from the
  Workbench, because they go deep in the tunnels.
- Later, each track can grow into its own camp building (the Pick track at the
  Forge, which now smelts ore (§6.4); an Outfitter; a Workshop) so the upgrade
  tree becomes a camp you can walk around. This version uses one Workbench,
  built so tracks can be split out later.

---

## 7. Tutorial

The starter quests **are** the tutorial. One step at a time; one short line of
hint; a glowing **guide trail** from the player to the next target.

| # | Step | Done when | Reward |
|---|---|---|---|
| 1 | Mine 5 ore | 5 ore collected | small coins |
| 2 | Sell at the Great Hearth | first sale | — |
| 3 | Buy a better pick | Pick level 2 | — |
| 4 | Build your first heater | first heater placed (it's free) | "First Heater" badge |
| 5 | Reach the Supply Cabin and thaw it out | cabin searched | Augers, levels 4–5, coins, "Thawed the Cabin" badge |

- Progress saves; a returning player resumes their step or skips the tutorial
  if it's done.
- After step 5, the hint line becomes optional goals ("Reach Blue Ice", "Build
  an auger"). Its exact content is the builder's call.

---

## 8. Multiplayer and social

### 8.1 Claims

- On join: assign the first free claim (1–6), load the player's profile, build
  their claim from seed + saved mined cells + saved machines, place them at
  their camp.
- On leave: save, move any visitors still inside to town, then reset that claim
  to blank so the next player can take it.
- Friends who join through Roblox land in the same server (Roblox default).

### 8.2 Visiting

- Anyone can walk into anyone's claim.
- Only the owner can mine, build, move machines, empty hoppers or search the
  cabin in a claim (checked on the server).

### 8.3 Warm Welcome

- A button (ProximityPrompt) at each claim's entrance, shown to visitors only.
- One welcome per visitor, per claim owner, per day (UTC).
- The owner gets a notification and a +1 on their sign and on the Most Welcomed
  leaderboard. The visitor gets a small coin tip (start: 10) as thanks.
- Stored: count in the owner's profile; "who I welcomed today" in the
  visitor's profile.

### 8.4 Leaderboards

Three physical boards in town, top 10, refreshed about once a minute,
covering all players (global):

- **Deepest Reach:** deepest z the player has mined.
- **Biggest Thaw:** number of grid cells in the player's claim (solid or
  mined) inside at least one of their heaters' warm zones, each counted once.
- **Most Welcomed:** total Warm Welcomes received.

### 8.5 Badges

At least: First Heater, Thawed the Cabin, Reached Blue Ice, Reached Deep Ice.
The owner creates badges in the Roblox Creator Hub (this may cost a small
amount of Robux depending on Roblox's current rules) and pastes their IDs into
Config (*Config.Badges*: firstHeater, cabin, blueIce, deepIce). An id of 0
means "not made yet" and nothing is awarded. The awarding is built
(exploration pass): First Heater when the free first heater is placed, Thawed
the Cabin when it thaws, and the band badges with the depth rewards.

---

## 9. Look and sound

- **Build step 1 uses grey boxes** (owner's call): judge the fun before the
  art. Models and UI art come from ForgeGUI in build step 2 onward, in a saved
  ForgeGUI style matching this section.
- **Style:** stylized low-poly, "frosted diorama." Chunky shapes, simple
  materials, Roblox lighting doing the heavy lifting. Not pixel art (fights
  Roblox's 3D lighting and looks muddy on phones).
- **Leaning cosy and warm** (owner's call, after the first concept art):
  firelight is the hero. Soft rounded shapes and pillowy snow; amber light
  pools that tint the snow gold; lanterns, chimney smoke and steam. The cold
  is gentle (powder blue and lavender shadows, light mist) and frames the
  warmth rather than overpowering it. Even deep tunnels keep a little warm
  glow. ForgeGUI style "Hearthfront — Frosted Diorama" v3 holds this brief,
  with the two cosy concept images as references (owner approved the look);
  concept images live in `docs/art/`.
- **Animation** (owner's call), from build step 2:
  - Much of the feel comes from code, written by the builder. For hits (owner's
    call after the first swing preview): ice chips fly off on every hit, with a
    bigger spray when the block breaks. No camera shake, and no squash or
    swell on blocks; the crack stage (a block shrinking and paling a little
    per hit) stays. Code also does coins flying to the counter, fire and
    lantern flicker, and chimney smoke.
  - Three hand-made character moves come first: **pickaxe swing**, **warming
    hands at the hearth**, **shivering when cold**. The builder makes them in
    Blender, run headless in the cloud session, on an R15-shaped rig, exported
    as FBX. The owner judges them from rendered preview clips.
  - Animations must be uploaded from the account that owns the experience, or
    they will not play in it.
  - ForgeGUI rigs to its own skeleton, not Roblox R15: use it for creatures
    and moving props, never player characters.
- **Colour story:**
  - Cold: pale blue, white, fog, drifting snow.
  - Warm: amber light, dark wet stone, steam.
  - Bands get darker and bluer with depth.
- All colours live in Config as named values.
- **Sound (placeholders from the Creator Store are fine):** pick swing, crack,
  block pop, ore pickup, coin tally, cold wind (louder as Warmth drops), fire
  crackle near heaters, black-out whoosh.

---

## 10. Technical shape

The builder decides the details; these are the decisions already made.

### 10.1 Project layout (Rojo)

```
default.project.json
src/
  server/      → ServerScriptService   (services: claims, mining, warmth,
                                         machines, economy, data, tutorial,
                                         leaderboards, welcome)
  client/      → StarterPlayerScripts  (controllers: mining input, HUD,
                                         build mode, tutorial trail, cold/warm
                                         atmosphere)
  shared/      → ReplicatedStorage     (Config, grid maths, world generation,
                                         remote definitions)
```

- One module per job. Short files with comments that explain *why*.
- `Config` is the only place for numbers, colours, sizes and badge IDs.
- Third-party code (ProfileStore) is vendored or installed with a package
  tool; *builder's call*.

### 10.2 Block grid rules

- The server keeps, per active claim, the set of mined cells (and can compute
  any cell's type from the seed).
- A block exists as a part **only if** it is solid **and** touches air or the
  outer face. Mining a block removes it and creates any of its 6 neighbours
  that are solid and now exposed.
- Blocks are created on the server so collisions are authoritative.
  `StreamingEnabled` limits what phones load; the town and wall face stay
  visible from a distance.
- Thawed look is applied to exposed blocks within any heater radius, both when
  a heater is placed or moved and when a block is newly exposed.

### 10.3 Server checks (anti-cheat basics)

- **Mine request:** must be the owner's claim, the cell must be an exposed
  solid block, within reach of the character (with tolerance), and no faster
  than the player's pick allows.
- **Place/move/pick-up:** owner only, valid empty cell, costs paid, limits
  respected.
- **Sell / buy / welcome / hopper / cabin:** all checked and applied on the
  server.
- The client never tells the server how much it earned.

### 10.4 What gets saved (per player)

- Coins; pack contents; bars carried; the Forge (queued ore, ready bars,
  progress on the current ore).
- Upgrade levels and forks; heaters placed (cells), carried, and whether the
  free one is used.
- The pinned goal ("" when none) and the deepest z mined (progression pass;
  older saves get both from Reconcile).
- The Supply Cabin's state ("frozen", "thawed", "searched") and the deepest
  band already rewarded (exploration pass; older saves get "frozen" and 1).
- Upgrade levels and fork choices; unlocks (augers, levels 4–5).
- Tutorial step; badges awarded (Roblox also tracks badges).
- Claim seed.
- **Mined cells:** a compact bitset (24×20×80 = 38,400 cells, about 5 KB).
- Machines: type, cell, hopper contents.
- Stats: deepest z, thaw count, welcomes received.
- Who you welcomed today.

### 10.5 Testing

- Pure-logic modules (grid maths, world generation, costs, warmth maths)
  get automated tests that Claude runs in the cloud workspace before every
  upload.
- Gameplay is checked by the owner in Studio playtests at checkpoints, helped
  by the automatic Studio self-check and the Studio-only dev panel (§11).
- Phone check: Studio's device emulator, plus at least one real phone before
  publishing.

---

## 11. Who does what

### What the owner said

- **Experience:** mostly none with code; new to Roblox Studio and Luau.
- **Role:** the owner doesn't want to write code. **Claude writes all of it.**
  The owner shapes the design, answers questions and playtests.
- **Computer:** Windows PC.
- **Getting versions into Studio:** automatic upload.
- **Art:** grey blocks first; art later.

### Claude

- Writes all code and its automated tests.
- Builds the place file and uploads each new version to the owner's experience
  through Roblox Open Cloud (`versionType=Saved`).
- Adds a **Studio self-check** that runs automatically when the owner presses
  Play in Studio. It prints a PASS/FAIL report to Output, so most checks need
  only a screenshot.
- Adds a **Studio-only dev panel** with buttons like "Fill pack" and "Warmth
  10%", so the owner can test edge cases without waiting. The server ignores
  these buttons outside Studio.
- Makes 3D models and interface art with **ForgeGUI**, from build step 2
  onward. Claude asks before generating a batch, because each model costs
  ForgeGUI credits. The owner connects ForgeGUI to their Roblox account once,
  so models publish straight to it; the game then loads them by asset ID.

### The owner

- Makes design calls and answers Claude's questions (multiple choice, with a
  write-in option).
- **One-time setup:**
  1. Install Roblox Studio.
  2. Create and publish a private experience.
  3. Turn on Studio access to API services.
  4. Set the server size to 6.
  5. Send Claude the experience and place IDs.
  6. Create an Open Cloud API key, entered through a secure form and never
     in chat.
- **Playtest checkpoints** (about 4 per build step):
  1. Open the latest version in Studio.
  2. Press Play.
  3. Follow a short checklist.
  4. Send screenshots or answers back.
- Doesn't edit the place in Studio, because uploads overwrite it. Any change
  goes through Claude.

---

## 12. Build order

Each step ends with something playable.

1. **The loop.**
   - Town with the Great Hearth, and one claim with its camp.
   - Block grid with depth bands and the three ores.
   - Mining (PC and phone) and the pack.
   - The camp Forge (smelt ore into bars), selling bars, the Warmth bar,
     blacking out.
   - Clear feedback through the loop: per-ore counts, toasts, markers,
     mining hints.
   - Saving and loading.

   **Done when:** you can mine, run low on warmth, sell, leave and rejoin with
   everything intact.
2. **Heat and machines.**
   - Workbench with the three tracks and their forks.
   - Heaters, the thaw look and faster mining, the wall-face glow.
   - Supply Cabin, then augers and hoppers.

   **Done when:** you can push to Blue Ice using heaters, thaw the cabin, and
   run augers.
3. **Ready to publish.**
   - Six claims per server, visiting rules, Warm Welcome.
   - Tutorial with the guide trail; leaderboards; badges.
   - Cold/warm atmosphere, sounds, phone polish, performance pass.

   **Done when:** a new player on a phone finishes the tutorial unaided and the
   game holds a steady frame rate with six players.

---

## 13. Left to the builder

- Block size, claim size, reach, and every starting number above (tune in
  playtests; keep them in Config).
- Ring geometry of the crater and how far apart claims sit.
- Wall-face glow technique; thaw visuals; crack stages; particles.
- HUD and menu layout (original, phone-first).
- Ore cluster shapes and generation details (respecting the tutorial guarantee).
- Packaging ProfileStore; chunking/streaming settings; remote design.
- Sounds and models (placeholders fine for steps 1–2).
- Post-tutorial optional goals.

---

## 14. Ideas parked for later updates (Roblox-proven)

- **Long Winter (rebirth):** let your claim refreeze for a permanent bonus and
  a fresh, colder glacier.
- **Monetization (cosmetic or convenience only):**
  - Heater glow colours, pickaxe skins and lantern styles that others can see.
  - An "Auto-Sled" game pass that brings auger hoppers home.
  - Premium Payouts happen automatically from day one.
- **Growth:** codes, group join reward, daily reward chest, offline earnings
  ("while you were away").
- **World:** frozen creatures that become helpers when thawed, cold-snap
  events, more landmarks, breaking through Ancient Ice.
- **Co-op:** let friends mine in your claim.
- **Camp buildings:** split each upgrade track into its own building.
- **Warm Welcome:** extra glow tiers for well-loved claims.
