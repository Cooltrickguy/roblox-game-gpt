# Playtest: the loop and the camp Forge

What changed: ore now has to be smelted at your camp Forge before the Great
Hearth will buy it (1 ore → 1 bar, same price, 2 seconds each). The HUD shows
more of the loop: ore counts, bars, the Forge, messages, markers and mining hints.
Design: spec §6.2 and §6.4.

Open the place in Studio and press Play. The Output window should end with
every self-check passing, including "one Forge prompt per camp", "your Forge is
set up and warm" and "Forge round trip: load, smelt, collect".

## The loop

1. You spawn at your camp. A stone Forge with a glowing mouth stands to your
   left. Its sign reads "<your name>'s Forge" and "Empty. Bring ore."
2. Mine a few ore blocks. Each one pops up "+1 Frostcopper" (or the ore's
   name) and the count beside its colour swatch, top left, goes up.
3. Walk to the Forge and press its prompt ("Use Forge", E on PC, tap on a
   phone). A message at the top says how much loaded and about how long it
   takes. The sign and the top-right "Forge:" line count down.
4. While it smelts, walk to the Great Hearth and press "Sell bars" with no
   bars. The message should say to smelt your ore at your camp Forge first.
5. Go back once the Forge line says bars are ready (or press **DEV → Smelt
   now**). Use the Forge again: it collects the bars. "Bars N · worth X"
   appears top right, and a "Sell N bars" marker shows over the Great Hearth.
6. Sell at the Great Hearth. The tally lists "<Ore> bar ×n" and coins count up.

## Edge cases

- **Full pack:** press **DEV → Fill pack**. The pack meter turns red, the
  banner says "Pack full. Load your Forge at camp.", and a "Forge: load ore"
  marker appears over your Forge once you're away from it. Aim at ore: the
  outline is amber and holding shows "Pack full. This ore will be lost."
  Break it: the popup says the ore was lost.
- **Forge full:** fill the pack and load it, three times in a row (the Forge
  holds 40, the pack 20). The third time, the message says how much stayed in
  your pack.
- **Out of reach:** aim at a block a few steps away. The outline is red and
  holding shows "Too far. Step closer." No swing happens.
- **Someone else's claim / Forge** (needs 2 players: Test → Clients and
  Servers → 2 players): aim at the other claim's blocks (red, "This is
  <name>'s claim"), and press the other camp's Forge prompt ("This is
  <name>'s Forge").
- **Blackout:** with ore and bars, press **DEV → Warmth 10%** and walk deep
  into the cold. You lose half your ore; bars stay. The message says so.
- **Rejoin:** load the Forge, stop, play again. The Forge still holds what was
  left, and bars you carried are still there.

## Screens and inputs

- Try the Studio device emulator (phone landscape, tablet) as well as PC:
  the top-left and top-right panels, the messages at the top centre and the
  bottom hint should not overlap or cut off text.
- On a phone, mining is touch-and-hold on a block; the hint shows while you hold.
