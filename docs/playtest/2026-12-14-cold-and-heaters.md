# Playtest: reading the cold and the heaters

What changed: the game now explains the cold instead of leaving you to guess.
The warmth bar says where you're warm or how long you have left. A message
warns you once when it's getting cold. The screen turns bluer and hazier in the
cold and clear and amber when you're warm. The heater button says why a heater
can't go where you stand. The glacier's outer face glows amber in front of
your heaters. Design: spec §6.2, §6.3 and §6.5.

Press Play in Studio. Every self-check in the Output should pass.

## The warmth line

1. At spawn (your camp), the line above the warmth bar says **"Warm: camp"**
   in amber.
2. Walk to the town: it says **"Warm: town"**.
3. Walk into your tunnels, out of the camp's warmth. It turns light blue and
   counts down from about **"Cold: 50s left"** (with a full bar in Snowpack
   at Coat level 1; deeper bands and Coat levels change it). It should tick
   down smoothly, about one second per second.
4. Dig deeper into Blue Ice (depth 25+). The time left drops faster, because
   the cold is stronger there.
5. Buy Coat level 2 at the Workbench: the time left goes up.
6. Stand next to a heater: it says **"Warm: heater"**.

## The cold warning

1. In the cold, press **DEV → Warmth 10%**. One message appears at the top:
   "Getting cold! Head back to camp or a heater." Frost creeps in and the
   warning sound plays, as before.
2. Stay in the cold: the message does **not** repeat every second.
3. Walk back to camp until the bar is full, then go into the cold and press
   **Warmth 10%** again: the message appears once more.

## The screen's mood

1. At camp the picture is clear and slightly warm.
2. Step into the cold: over about a second, the picture turns a little bluer
   and hazier.
3. Dig into Blue Ice, then Deep Ice: each band is a little colder-looking.
4. Step next to a heater: the warm look comes back.
5. Check: text and ore colours must stay easy to read in every mood. If any
   mood feels too strong, say which one (the numbers are in `Theme.Mood`).

## The heater button

1. At camp, the heater button is dimmed and says **"Place heater / Stand in
   your tunnel"**.
2. In your tunnel, standing on the floor, it lights up and shows the cost
   (or "Free" / "Carrying 1").
3. Jump into a cell over a mined-out drop (nothing under you): it dims and
   says **"Needs solid ground"**.
4. Stand in the same cell as a heater: **"Already a heater here"**.
5. With too few coins or bars, it dims and shows the price, so you know what
   you need.
6. Pressing it while dimmed still sends a clear message saying why.

## The wall-face glow

1. Place a heater a few blocks into your tunnel. Walk back out to camp and
   look at the glacier's face: the ice around your tunnel entrance glows a
   soft amber.
2. Place a heater much deeper (20+ blocks in): the face glows in front of it
   too, roughly a circle the size of the heater's warm area.
3. Pick the heater up: the glow goes away.
4. From the town, look at all the camps: claims with heaters show glowing
   patches. Check it reads clearly but isn't blinding.
5. Ore in the glowing patch keeps its own colour.
6. Leave and rejoin: the glow comes back where your heaters are.

## Phones and small screens

1. Use Studio's device emulator on a small phone. The warmth line stays on one
   line and readable; the heater button's two lines fit inside it.
2. On a phone, the mood changes shouldn't stutter (they're a single colour
   grade and haze).

## Tell me

- Is the countdown helpful, or too stressful? Would "Cold" alone be better?
- Is the warning message at the right time (25% warmth)?
- Is the glow too bright, too dim, or just right from the town?
