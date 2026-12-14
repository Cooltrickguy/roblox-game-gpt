# Playtest: the Supply Cabin and depth rewards

What changed: digging deeper now pays off in two new ways.

- **The Supply Cabin.** Every claim has a frozen wooden cabin at depth 20–22,
  on the floor, straight in from the camp. Thaw it with a heater, then search
  it: you get 250 coins and upgrade **levels 4 and 5** open on every track.
  Until then those levels say "Needs cabin". Levels you already bought are
  kept.
- **Depth rewards.** The first time you mine into Blue Ice (depth 25) and
  into Deep Ice (depth 50), you get a free carried heater. If you're already
  at the 8-heater limit, you get 150 coins instead.

Design: spec §5.3, §5.5, §6.7 and §8.5.

Press Play in Studio. Every self-check in the Output should pass, including
"the Supply Cabin's cells are never mined", "the Supply Cabin is built and its
state is published", "the cabin can be searched from in front of its door" and
"depth rewards are up to date".

The DEV panel (Studio only) has two new buttons:

- **Thaw cabin** thaws your cabin without a heater.
- **Refreeze cabin** freezes it again and forgets the depth you've reached,
  so digging down earns the depth rewards again. Levels you bought stay.

"All tracks +1" still ignores the cabin, so you can test level 4 and 5
effects quickly.

## Finding the cabin

1. Start a fresh save (or press Refreeze cabin). Open the Workbench. Under
   the four rows, a line says **"Supply Cabin (depth 20): frozen. Thaw it
   with a heater, then search it to open levels 4 and 5."**
2. Get any track to level 3. Its Buy button now says **"Needs cabin"** with
   the price under it, and there's no "Set as goal" button on that row.
   Pressing it says "Levels 4 and 5 unlock at the Supply Cabin. Thaw it with
   a heater, then search it."
3. With every track at level 3 (use "All tracks +1" twice), the HUD goal
   reads **"Next: thaw the Supply Cabin (depth 20)"** and its bar fills as
   you dig deeper.
4. Dig straight in from the camp, along the middle. Watch the Depth number
   on the HUD.
   - From **depth 10**, a marker saying **"Supply Cabin"** points at it.
   - From about **depth 12**, the cabin's sign shows through the ice:
     **"Supply Cabin / Frozen. Place a heater nearby to thaw it."**
5. Uncover a cabin wall. Its blocks are frosted wood. Swinging at one does
   nothing and says **"That's the Supply Cabin. It can't be mined."** The
   outline is red.
6. Check the frosted door and the dark lamp on the side facing the camp.

## Thawing and searching

1. Place a heater within 5 blocks of the cabin (the free first heater works).
   - The message says **"The Supply Cabin is thawing! Go and search it."**
   - The walls you can see turn warm brown, the door darkens and the lamp
     lights.
   - The sign says **"Thawed! Search it."**
2. Pick the heater up again. The cabin stays thawed.
3. The marker now says **"Search the cabin"** and hides when you get close.
4. Hold **Search** (1 second). Try it from the door, from the side and from
   on top. It should reach from all of them.
5. You get **"You searched the Supply Cabin: +250 coins. Upgrade levels 4 and
   5 are open!"**. The coins go up by 250 and the sign says **"Searched"**.
6. At the Workbench, levels 4 and 5 can be bought. The cabin line says
   **"Supply Cabin: searched. Levels 4 and 5 are open."** in green.
7. Leave and rejoin. The cabin is still searched, the walls are warm, and
   the prompt is gone.

## Depth rewards

1. With room for more heaters, dig until the Depth number reaches 25.
   - **"You reached Blue Ice! Here's a free heater for the cold ahead."**
   - The carried heater count goes up by one.
2. Do the same at depth 50 for Deep Ice.
3. Fill up to 8 heaters (placed plus carried), press Refreeze cabin, then dig
   to 25 again. You get **"+150 coins (you're at the heater limit)"** instead
   of a heater.
4. An old save that's already deep: after joining, both rewards arrive a few
   seconds in (after the HUD is ready), once each.

## Other players

1. Visit another player's claim. Their cabin's Search prompt (if thawed) says
   **"This is Sam's Supply Cabin. Yours is in your own claim."** and does
   nothing.
2. When a player leaves, their cabin's door, lamp and sign go too. The next
   player in that slot gets their own.

## Things to judge

- Is depth 20 the right distance for levels 4–5? About 15 blocks of digging
  in Snowpack, with the free first heater.
- Is 250 coins worth it? It's 62% of a level 4 (400 coins).
- Does the cabin read as a cabin? It's made of blocks: frosted when frozen,
  warm wood when thawed, with a door and a lamp.
- Does the sign showing through the ice from about 8 blocks away help, or
  give too much away?
- Does the free heater on reaching Blue Ice and Deep Ice make the colder ice
  less punishing without making the heater cost pointless?

## Badges (owner setup)

Badge ids are 0 until you make the badges in the Creator Hub and paste the
ids into `Config.Badges`. Until then nothing is awarded. The badges are:

- `firstHeater`: given when your free first heater goes down.
- `cabin`: "Thawed the Cabin".
- `blueIce`: "Reached Blue Ice".
- `deepIce`: "Reached Deep Ice".
