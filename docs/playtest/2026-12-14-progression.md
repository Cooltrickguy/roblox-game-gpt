# Playtest: progression and goals

What changed: every upgrade now says what it does in play, and the HUD always
shows what you're saving for. Pick levels 2 and 4 hit a little harder, so
every level saves swings where you mine (owner's call). Costs and ore prices
are the same as before. Design: spec §6.7 and §10.4.

Press Play in Studio. Every self-check in the Output should pass, including
"the goal and deepest depth are published".

## The goal line

1. With a fresh save, look under the coins (top right). A small panel says
   **"Next: Pick level 2 · 0/50"** with an empty bar.
2. Mine, smelt and sell. The bar fills as coins come in. At 50 it turns green
   and says **"ready to buy"**.
3. The sell tally (middle of the screen) ends with a green line, e.g.
   **"18 more coins for Pick level 2."** or **"You can buy Pick level 2 at
   your Workbench!"**
4. Buy Pick level 2. The goal moves to **Coat level 2**, then Pack, then
   Forge, then Pick level 3, and so on (cheapest first; Coat before Pack).
5. On a phone-sized screen (Studio device emulator), the goal panel sits under
   the wallet and doesn't cover the heater button.

## Pinning a goal

1. At your Workbench, press **"Set as goal"** on the Forge row. A message
   says "Goal set: Forge level 2." The button turns gold and says "Your goal",
   the Forge row is outlined, and the HUD switches to the Forge.
2. Press it again: "Goal cleared. Showing the cheapest upgrade." The HUD goes
   back to the suggestion.
3. Pin a track and buy its next level: it stays your goal at the level after.
   When that track reaches level 5, the pin clears by itself.
4. Leave and rejoin: the pinned goal is still there.

## What each row says

1. Open the Workbench with a fresh save. Under each row's numbers, a green
   line says what the next level means:
   - Pick: **"Swings: Snowpack ore 4 → 2 · Blue Ice 4 → 3, ore 6 → 4"**
   - Pack: **"Carry 10 more ore each trip"**
   - Coat: **"Full bar lasts: Snowpack 50s → 57s · Blue Ice 32s → 36s"**
   - Forge: **"A full pack smelts in 40s → 32s"**
2. A Buy button you can't afford says how many more coins you need
   ("Buy 150 / 68 more").
3. Mine into Deep Ice (depth 50+), then come back: the Pick and Coat lines
   now talk about Blue Ice and Deep Ice instead.
4. Check that the swing counts match what you feel: e.g. at Pick level 2,
   Snowpack ore breaks in 2 swings.
5. At level 5 a row says "Top level" and has no goal button.

## Pick feel

1. Pick level 2: Snowpack ore takes 2 swings (was 3). Ice still takes 2.
2. Pick level 4: Snowpack ore takes 1 swing; Deep Ice takes 2 (was 3).
3. Nothing else about mining changed: same swing speed, same chips.

## Old saves

1. Join with a save from before this change (any save with upgrades). Levels,
   forks, heaters, coins and bars are all kept. The goal starts as the
   suggestion; depth starts at 0 and grows as you mine.

## Tell me

- Does the goal line help you decide what to buy?
- Are the green lines clear, or too long on a phone?
- Does any upgrade still feel like it did nothing?
