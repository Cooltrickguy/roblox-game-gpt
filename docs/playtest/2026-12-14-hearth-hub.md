# Playtest: the Hearth hub

What changed: the town now tells you where to go. A board above the Great
Hearth explains the loop, a path runs from the Hearth to every camp, and each
camp has a gate sign with its owner's name. Prompts say exactly what they'll
do, a marker shows the way back to your camp, and buying an upgrade flashes
its row. Gamepads can now mine, place heaters and use the Workbench. Design:
spec §5.1, §6.1 and §6.2.

Press Play in Studio. Every self-check in the Output should pass, including
"every camp has a sign, a path and a CampPosition", "paths stop short of every
camp's warm zone" and "your camp's sign shows your name".

## Finding your way

1. Walk out of your camp toward town. You pass under a wooden gate sign that
   says **"<your name>'s camp"** (on both sides). Free camps say "Free camp".
2. Follow the path to the middle. Above the Great Hearth, a board says
   "Great Hearth" and the four steps: mine, smelt at your Forge, sell here,
   upgrade at your Workbench. Check it reads from your camp, and that it
   doesn't clash with the "Sell 5 bars" marker.
3. In town, a marker over your camp says **"Your camp"**, or **"Your camp:
   2 upgrades to buy"** when you can afford some. It hides once you're back at
   camp.
4. At camp, the warmth line says **"Warm: camp"** (it used to say "Warm: town"
   in some spots, because the camp sits inside the town's warmth).

## Prompts that say what they'll do

1. Great Hearth with no bars: **"Nothing to sell yet"**. With bars: **"Sell 5
   bars (120 coins)"**. Pressing it with nothing still explains why.
2. Your Forge with ore in the pack: **"Load 12 ore"**. With bars ready too:
   **"Collect 3 bars, load 12 ore"**. When the Forge is full: **"Forge
   full"** (or just the collect part). Empty-handed: "Use Forge".
3. Your Workbench: **"Upgrade (2 affordable)"**, or "Upgrade" when you can't
   afford anything.
4. Another player's Forge and Workbench still say "Use Forge" and "Upgrade".

## Buying

1. Buy an upgrade: the row flashes green, the coins drop, and the message
   appears at the top.

## Gamepad (Studio: plug in a controller, or use an emulator)

1. A small white dot appears in the middle of the screen. Point it at a block
   and hold **R2** to mine. The outline and hints work as with a mouse.
2. Press **X** at the Hearth, Forge and Workbench (Roblox prompts).
3. At the Workbench the first Buy button is selected; move with the stick or
   d-pad, press A to buy, **B** to close.
4. In your tunnel, press **Y** to place a heater. The heater button shows a
   small "Y" tag (an "H" tag on keyboard, where **H** places a heater).
5. Switch back to the mouse: the dot hides and the tag shows "H".

## Phones

1. The gate signs, board and markers stay readable on a small screen.
2. The heater button has no key tag on touch.

## Tell me

- Is it obvious where to sell and where to upgrade?
- Is the board above the Hearth too big, too small, or in the way?
- Should the paths or gate signs look different?
