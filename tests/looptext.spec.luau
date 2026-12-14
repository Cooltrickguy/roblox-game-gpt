--!strict
-- LoopText: the short messages that tell players what just happened in the
-- mine → Forge → Great Hearth loop, and what to do next.

local Config = require("../src/shared/Config")
local LoopText = require("../src/shared/Logic/LoopText")
local expect = require("./expect")

local tests = {}

local function use(fields: { [string]: number })
	local report = { collected = 0, loaded = 0, leftInPack = 0, queued = 0, secondsLeft = 0 }
	for key, value in fields do
		report[key] = value
	end
	return LoopText.forgeUse(report)
end

tests["duration reads as seconds, then minutes and seconds"] = function()
	expect.equal(LoopText.duration(0), "0s")
	expect.equal(LoopText.duration(5), "5s")
	expect.equal(LoopText.duration(4.2), "5s", "rounds up")
	expect.equal(LoopText.duration(65), "1m 05s")
end

tests["an empty Forge with an empty pack asks for ore"] = function()
	local text, kind = use({})
	expect.equal(text, "Your Forge is empty. Bring ore from the glacier.")
	expect.equal(kind, "info")
end

tests["loading ore says how long smelting takes"] = function()
	local text, kind = use({ loaded = 6, queued = 6, secondsLeft = 12 })
	expect.equal(text, "Loaded 6 ore. Smelting, about 12s.")
	expect.equal(kind, "good")
end

tests["collecting bars points to the Great Hearth"] = function()
	local text, kind = use({ collected = 3 })
	expect.equal(text, "Collected 3 bars. Sell them at the Great Hearth.")
	expect.equal(kind, "good")
	expect.equal((use({ collected = 1 })), "Collected 1 bar. Sell it at the Great Hearth.")
end

tests["collecting and loading at once says both"] = function()
	local text, kind = use({ collected = 3, loaded = 5, queued = 5, secondsLeft = 10 })
	expect.equal(text, "Collected 3 bars. Loaded 5 ore, about 10s.")
	expect.equal(kind, "good")
end

tests["a full Forge says how much ore stayed in the pack"] = function()
	local text, kind = use({ loaded = 4, leftInPack = 6, queued = 40, secondsLeft = 80 })
	expect.equal(text, "Loaded 4 ore. Forge full: 6 ore stayed in your pack.")
	expect.equal(kind, "warn")
	text, kind = use({ leftInPack = 5, queued = 40, secondsLeft = 80 })
	expect.equal(text, "Forge full: 5 ore stayed in your pack. 1m 20s left.")
	expect.equal(kind, "warn")
end

tests["nothing new but still smelting says how long is left"] = function()
	local text, kind = use({ queued = 4, secondsLeft = 8 })
	expect.equal(text, "Still smelting 4 ore, 8s left.")
	expect.equal(kind, "info")
end

tests["selling with no bars but ore in the pack sends you to the Forge"] = function()
	local text, kind = LoopText.sellHint(0, 5)
	expect.equal(text, "Smelt your ore at your camp Forge first.")
	expect.equal(kind, "warn")
end

tests["selling with nothing at all explains the loop"] = function()
	local text, kind = LoopText.sellHint(0, 0)
	expect.equal(text, "Nothing to sell yet. Mine ore, smelt it at your Forge, then sell bars here.")
	expect.equal(kind, "info")
end

tests["the Forge sign shows smelting and bars ready"] = function()
	expect.equal(LoopText.forgeSign(0, 0, 0), "Empty. Bring ore.")
	expect.equal(LoopText.forgeSign(12, 0, 24), "Smelting 12 ore, 24s left")
	expect.equal(LoopText.forgeSign(0, 3, 0), "3 bars ready")
	expect.equal(LoopText.forgeSign(2, 1, 4), "Smelting 2 ore, 4s left\n1 bar ready")
end

tests["mining hints explain why a swing won't work"] = function()
	expect.equal(LoopText.miningHint("tooFar"), "Too far. Step closer.")
	expect.equal(LoopText.miningHint("notYours", "Sam"), "This is Sam's claim. Mine in your own.")
	expect.equal(LoopText.miningHint("fullOre"), "Pack full. This ore will be lost.")
	expect.equal(LoopText.miningHint("ok"), nil)
	expect.equal(LoopText.miningHint("cabin"), "That's the Supply Cabin. It can't be mined.")
end

tests["the pack-full banner sends you to the Forge"] = function()
	expect.equal(LoopText.packFull(), "Pack full. Load your Forge at camp.")
end

tests["ore pickup popups say what you got, or that it was lost"] = function()
	expect.equal(LoopText.orePickup("Frostcopper", true), "+1 Frostcopper")
	expect.equal(LoopText.orePickup("Emberstone", false), "Pack full: Emberstone lost")
end

tests["someone else's Forge points you to your own"] = function()
	expect.equal(LoopText.forgeNotYours("Sam"), "This is Sam's Forge. Yours is at your own camp.")
	expect.equal(LoopText.forgeNotYours(nil), "This camp is free. Your Forge is at your own camp.")
end

tests["the HUD bars line shows what your bars are worth"] = function()
	expect.equal(LoopText.barsLine(0, 0), "Bars 0")
	expect.equal(LoopText.barsLine(1, 60), "Bars 1 · worth 60")
	expect.equal(LoopText.barsLine(12, 340), "Bars 12 · worth 340")
end

tests["the HUD Forge line shows smelting and bars ready"] = function()
	expect.equal(LoopText.forgeLine(0, 0, 0), "Forge empty")
	expect.equal(LoopText.forgeLine(12, 0, 24), "Forge: 12 ore, 24s")
	expect.equal(LoopText.forgeLine(0, 3, 0), "Forge: 3 bars ready")
	expect.equal(LoopText.forgeLine(0, 1, 0), "Forge: 1 bar ready")
	expect.equal(LoopText.forgeLine(4, 2, 8), "Forge: 2 ready, 4 ore left")
end

tests["map markers name where to go next"] = function()
	expect.equal(LoopText.forgeMarker(0, true), "Forge: load ore")
	expect.equal(LoopText.forgeMarker(3, false), "Forge: 3 bars ready")
	expect.equal(LoopText.forgeMarker(1, true), "Forge: 1 bar ready")
	expect.equal(LoopText.hearthMarker(5), "Sell 5 bars")
	expect.equal(LoopText.hearthMarker(1), "Sell 1 bar")
end

tests["Workbench messages: bought, refused, fork chosen"] = function()
	expect.equal(LoopText.upgradeBought("Pick", 2, "Damage 2.25"), "Pick level 2: Damage 2.25")
	expect.equal(LoopText.upgradeRefused("max", 0), "Already at the top level.")
	expect.equal(LoopText.upgradeRefused("coins", 150), "You need 150 coins for that.")
	expect.equal(LoopText.upgradeRefused("far", 0), "Use the Workbench at your own camp.")
	expect.equal(LoopText.forkChosen("IceBreaker"), "Ice Breaker chosen. You can swap it here any time, free.")
end

tests["every fork has a name and a one-line description"] = function()
	for _, forks in Config.Upgrades.forks do
		for _, forkId in forks do
			expect.truthy(LoopText.forkName(forkId) ~= forkId or forkId == "", `{forkId} has a display name`)
			expect.truthy(#LoopText.forkText(forkId) > 10, `{forkId} has a description`)
		end
	end
	expect.equal(LoopText.forkName("WideSwing"), "Wide Swing")
end

tests["heater messages: why not, placed, picked up"] = function()
	expect.equal(LoopText.heaterRefused("notInClaim", Config), "Stand in your own tunnels to place a heater.")
	expect.equal(LoopText.heaterRefused("noSupport", Config), "A heater needs solid ground under it.")
	expect.equal(LoopText.heaterRefused("occupied", Config), "There's already a heater here.")
	expect.equal(LoopText.heaterRefused("limit", Config), "Your claim already has 8 heaters.")
	expect.equal(LoopText.heaterRefused("cost", Config), "A heater costs 150 coins and 3 Emberstone bars.")
	expect.equal(LoopText.heaterPlaced("free"), "Your first heater is free! It warms and thaws the ice around it.")
	expect.equal(LoopText.heaterPlaced("stock"), "Heater placed.")
	expect.equal(LoopText.heaterPlaced("buy"), "Heater built and placed.")
	expect.equal(LoopText.heaterPickedUp(), "Heater picked up. Place it again any time, free.")
end

tests["the heater button says what placing one costs"] = function()
	expect.equal(LoopText.heaterButton(0, true, 0, Config), "Place heater\nFree")
	expect.equal(LoopText.heaterButton(2, false, 3, Config), "Place heater\nCarrying 2")
	expect.equal(LoopText.heaterButton(0, false, 3, Config), "Place heater\n150 coins + 3 Emberstone bars")
	expect.equal(LoopText.heaterButton(0, false, 8, Config), "Heaters 8/8")
end

tests["the heater button says why it can't place here"] = function()
	expect.equal(LoopText.heaterButton(0, true, 0, Config, "notInClaim"), "Place heater\nStand in your tunnel")
	expect.equal(LoopText.heaterButton(1, false, 0, Config, "noSupport"), "Place heater\nNeeds solid ground")
	expect.equal(LoopText.heaterButton(1, false, 0, Config, "occupied"), "Place heater\nAlready a heater here")
	expect.equal(LoopText.heaterButton(0, true, 0, Config, ""), "Place heater\nFree", "empty reason: fine here")
	expect.equal(LoopText.heaterButton(0, false, 3, Config, "cost"), "Place heater\n150 coins + 3 Emberstone bars")
end

tests["the warmth line says where you're warm, or how long the cold allows"] = function()
	expect.equal(LoopText.warmthLine("Camp", nil), "Warm: camp")
	expect.equal(LoopText.warmthLine("Town", nil), "Warm: town")
	expect.equal(LoopText.warmthLine("Heater", nil), "Warm: heater")
	expect.equal(LoopText.warmthLine(nil, 24.2), "Cold: 25s left")
	expect.equal(LoopText.warmthLine(nil, 65), "Cold: 1m 05s left")
	expect.equal(LoopText.warmthLine(nil, nil), "Cold")
end

tests["the cold warning sends you somewhere warm"] = function()
	expect.equal(LoopText.coldWarning(), "Getting cold! Head back to camp or a heater.")
end

tests["Second Wind says what happened"] = function()
	expect.equal(LoopText.secondWind(), "Second Wind! Warmth refilled once. Head somewhere warm.")
end

tests["someone else's heater says whose it is"] = function()
	expect.equal(LoopText.heaterNotYours("Sam"), "This is Sam's heater.")
end

tests["the goal line shows what you're saving for"] = function()
	expect.equal(LoopText.goalLine("Coat", 2, 32, 50), "Next: Coat level 2 · 32/50")
	expect.equal(LoopText.goalLine("Coat", 2, 60, 50), "Next: Coat level 2 · ready to buy")
	expect.equal(LoopText.goalLine(nil, 0, 0, 0), "Every upgrade bought!")
end

tests["after a sale, how close the goal is"] = function()
	expect.equal(LoopText.goalAfterSale("Pick", 3, 132, 150), "18 more coins for Pick level 3.")
	expect.equal(LoopText.goalAfterSale("Pick", 3, 150, 150), "You can buy Pick level 3 at your Workbench!")
	expect.equal(LoopText.goalAfterSale(nil, 0, 10, 0), nil)
end

tests["setting and clearing a goal"] = function()
	expect.equal(LoopText.goalSet("Pack", 2), "Goal set: Pack level 2.")
	expect.equal(LoopText.goalCleared(), "Goal cleared. Showing the cheapest upgrade.")
	expect.equal(LoopText.goalButton(true), "Your goal")
	expect.equal(LoopText.goalButton(false), "Set as goal")
end

tests["the Great Hearth's prompt says what selling gets you"] = function()
	expect.equal(LoopText.hearthPrompt(0, 0), "Nothing to sell yet")
	expect.equal(LoopText.hearthPrompt(1, 20), "Sell 1 bar (20 coins)")
	expect.equal(LoopText.hearthPrompt(5, 120), "Sell 5 bars (120 coins)")
end

tests["your Forge's prompt says what it will do"] = function()
	expect.equal(LoopText.forgePrompt(3, 12, 12), "Collect 3 bars, load 12 ore")
	expect.equal(LoopText.forgePrompt(1, 0, 0), "Collect 1 bar")
	expect.equal(LoopText.forgePrompt(0, 12, 12), "Load 12 ore")
	expect.equal(LoopText.forgePrompt(0, 5, 12), "Load 5 ore", "only what fits")
	expect.equal(LoopText.forgePrompt(0, 0, 12), "Forge full")
	expect.equal(LoopText.forgePrompt(0, 0, 0), "Use Forge")
end

tests["your Workbench's prompt says how many upgrades you can afford"] = function()
	expect.equal(LoopText.workbenchPrompt(0), "Upgrade")
	expect.equal(LoopText.workbenchPrompt(2), "Upgrade (2 affordable)")
end

tests["camp signs and the camp marker"] = function()
	expect.equal(LoopText.campSign("Sam"), "Sam's camp")
	expect.equal(LoopText.campSign(nil), "Free camp")
	expect.equal(LoopText.campSign(""), "Free camp")
	expect.equal(LoopText.campMarker(0), "Your camp")
	expect.equal(LoopText.campMarker(1), "Your camp: 1 upgrade to buy")
	expect.equal(LoopText.campMarker(3), "Your camp: 3 upgrades to buy")
end

tests["the Great Hearth's board explains the loop"] = function()
	local title, lines = LoopText.hearthBoard()
	expect.equal(title, "Great Hearth")
	expect.equal(#lines, 4, "four lines")
	expect.equal(lines[1], "1. Mine ore in your glacier")
	expect.equal(lines[2], "2. Smelt it at your camp's Forge")
	expect.equal(lines[3], "3. Sell bars here")
	expect.equal(lines[4], "4. Upgrade at your camp's Workbench")
end

tests["Supply Cabin messages"] = function()
	expect.equal(
		LoopText.upgradeRefused("cabin", 0),
		"Levels 4 and 5 unlock at the Supply Cabin. Thaw it with a heater, then search it."
	)
	expect.equal(LoopText.cabinGoal(20), "Next: thaw the Supply Cabin (depth 20)")
	expect.equal(LoopText.cabinSign("frozen"), "Supply Cabin\nFrozen. Place a heater nearby to thaw it.")
	expect.equal(LoopText.cabinSign("thawed"), "Supply Cabin\nThawed! Search it.")
	expect.equal(LoopText.cabinSign("searched"), "Supply Cabin\nSearched")
	expect.equal(LoopText.cabinThawed(), "The Supply Cabin is thawing! Go and search it.")
	expect.equal(LoopText.cabinSearched(250), "You searched the Supply Cabin: +250 coins. Upgrade levels 4 and 5 are open!")
	expect.equal(LoopText.cabinMarker(), "Search the cabin")
	expect.equal(LoopText.lockedButton(), "Needs cabin")
	expect.equal(LoopText.cabinStatus("frozen", 20), "Supply Cabin (depth 20): frozen. Thaw it with a heater, then search it to open levels 4 and 5.")
	expect.equal(LoopText.cabinStatus("thawed", 20), "Supply Cabin (depth 20): thawed. Search it to open levels 4 and 5.")
	expect.equal(LoopText.cabinStatus("searched", 20), "Supply Cabin: searched. Levels 4 and 5 are open.")
end

tests["depth milestone messages"] = function()
	expect.equal(LoopText.milestone("Blue Ice", "heater", 0), "You reached Blue Ice! Here's a free heater for the cold ahead.")
	expect.equal(LoopText.milestone("Deep Ice", "coins", 150), "You reached Deep Ice! +150 coins (you're at the heater limit).")
	expect.equal(LoopText.cabinFindMarker(), "Supply Cabin")
	expect.equal(LoopText.cabinGoal(20, "thawed"), "Next: search the Supply Cabin (depth 20)")
	expect.equal(LoopText.cabinGoal(20, "frozen"), "Next: thaw the Supply Cabin (depth 20)")
	expect.equal(LoopText.cabinNotYours("Sam"), "This is Sam's Supply Cabin. Yours is in your own claim.")
end

return tests
