# Playtest: the Workbench and heaters

What changed: each camp has a Workbench (right of the spawn, the Forge is on
the left) with four upgrade tracks: Pick, Pack, Coat and Forge. From level 3,
Pick, Pack and Coat each offer two forks. Heaters can be placed in your
tunnels: they warm and thaw the ice around them. Design: spec §6.5 and §6.7.

Press Play in Studio. Every self-check in the Output should pass, including
"one Workbench prompt per camp", "upgrade levels are published" and
"placed heaters have models".

## Upgrades

1. Press **DEV → +500 coins**, walk to the Workbench and press "Upgrade".
   The screen lists Pick, Pack, Coat and Forge at level 1/5.
2. Buy Pick level 2 (50). Coins drop, the row shows "Damage 2.25 → 3", and a
   message confirms it. Snowpack should now break in fewer swings.
3. Buy Pack level 2: the pack meter shows /30.
4. Buy Coat level 2: warmth drains a little slower in the cold.
5. Buy Forge level 2: the Forge smelts faster (1.6s per ore) and holds 60.
6. Try to buy with too few coins: the message says how many you need.
7. Get a track to level 3 (or press **DEV → All tracks +1** twice). Two fork
   buttons appear. Choose one, then swap: both are free.
   - **Wide Swing:** hits also crack the blocks either side.
   - **Ice Breaker:** much faster in Blue Ice and Deep Ice (depth 25+).
   - **Big Pack:** the pack meter jumps (45 → 67 at level 3).
   - **Ore Sense:** in your tunnels, glowing dots show ore hidden in the ice
     within 3 blocks.
   - **Thick Coat:** slower drain again.
   - **Second Wind:** let warmth run out once in the cold. It refills to 30
     with a message instead of blacking out. The second time on the same trip
     you black out. Back at camp, it's ready again.
8. Walk away from the open Workbench screen: it closes by itself.
9. Leave and rejoin: levels and forks are kept.

## Heaters

1. The heater button on the right says "Place heater / Free".
2. At camp, press it: "Stand in your own tunnels to place a heater."
3. Dig a short tunnel, stand in it and press it. A small glowing heater
   appears at your feet; the ice around it turns to dark wet stone, and it
   mines faster. Standing near it keeps you warm.
4. Press the button again in the same spot: "There's already a heater here."
5. Press it somewhere else: it now asks for 150 coins + 3 Emberstone bars.
   Without them, the message says the price. **DEV → +1 heater's cost**
   gives you exactly enough.
6. Hold the heater's "Pick up" prompt. It disappears, the ice freezes back,
   and the button says "Carrying 1". Placing it again is free.
7. Jump and press the button in mid-air over a hole: "A heater needs solid
   ground under it." (If you land first, it places normally.)
8. Leave and rejoin: your heaters are where you left them, with the ice
   around them still thawed.
9. With two players, the other player's "Pick up" prompt on your heater says
   it's yours.

## Screens

- Check the Workbench screen in the phone and tablet emulators: rows scroll,
  buttons are easy to tap, nothing is cut off.
- The heater button shouldn't overlap the top-right panel or the jump button.
