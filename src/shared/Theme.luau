--!strict
-- How things look and sound. Config holds numbers and strings; colours,
-- materials and sound ids live here so the art pass (build step 2) only
-- touches this file.
--
-- Build step 1 is grey-box: plain materials and one clear tint per block type,
-- so each block type is easy to tell apart while playtesting.

local Theme = {}

-- Keyed by Config.Cells values (0 = Air has no look: it is empty space).
Theme.Cells = {
	[1] = { color = Color3.fromRGB(226, 230, 235), material = Enum.Material.SmoothPlastic }, -- Snowpack
	[2] = { color = Color3.fromRGB(150, 185, 215), material = Enum.Material.SmoothPlastic }, -- Blue Ice
	[3] = { color = Color3.fromRGB(80, 105, 150), material = Enum.Material.SmoothPlastic }, -- Deep Ice
	[4] = { color = Color3.fromRGB(205, 120, 75), material = Enum.Material.SmoothPlastic }, -- Frostcopper
	[5] = { color = Color3.fromRGB(165, 115, 225), material = Enum.Material.SmoothPlastic }, -- Glimmerite
	[6] = { color = Color3.fromRGB(235, 70, 45), material = Enum.Material.SmoothPlastic }, -- Emberstone
	[7] = { color = Color3.fromRGB(175, 195, 215), material = Enum.Material.WoodPlanks }, -- Supply Cabin, frozen
}

-- The town and the fixed parts of each claim (grey-box).
Theme.World = {
	ground = { color = Color3.fromRGB(200, 204, 210), material = Enum.Material.SmoothPlastic },
	rock = { color = Color3.fromRGB(90, 90, 96), material = Enum.Material.SmoothPlastic },
	ancientIce = { color = Color3.fromRGB(25, 35, 70), material = Enum.Material.SmoothPlastic },
	frozenFace = { color = Color3.fromRGB(180, 205, 225), material = Enum.Material.SmoothPlastic },
	hearth = { color = Color3.fromRGB(150, 70, 40), material = Enum.Material.SmoothPlastic },
	hearthLight = Color3.fromRGB(255, 170, 80),
	spawn = { color = Color3.fromRGB(170, 175, 185), material = Enum.Material.SmoothPlastic },
	forge = { color = Color3.fromRGB(95, 82, 78), material = Enum.Material.SmoothPlastic },
	forgeGlow = Color3.fromRGB(255, 140, 60),
	workbench = { color = Color3.fromRGB(150, 105, 70), material = Enum.Material.WoodPlanks },
	heaterBase = { color = Color3.fromRGB(70, 66, 64), material = Enum.Material.Slate },
	heaterBody = { color = Color3.fromRGB(150, 80, 50), material = Enum.Material.Metal },
	heaterGlow = Color3.fromRGB(255, 165, 70),
	-- Ice inside a heater's radius: wet dark stone. Ore keeps its own colour.
	thawed = { color = Color3.fromRGB(96, 80, 70), material = Enum.Material.Slate },
	-- The outer face in front of a heater, however deep: a warm glow the town can see.
	faceGlow = { color = Color3.fromRGB(180, 100, 52), material = Enum.Material.Neon },
	oreSense = 0.35, -- transparency of the Ore Sense glow markers
	-- The Supply Cabin once a heater thaws it: warm wood, a door and a lamp.
	cabinThawed = { color = Color3.fromRGB(140, 95, 60), material = Enum.Material.WoodPlanks },
	cabinDoor = { color = Color3.fromRGB(85, 55, 35), material = Enum.Material.WoodPlanks },
	cabinLamp = Color3.fromRGB(255, 180, 100),
	-- The hub: packed paths from the Great Hearth to each camp, and wooden signs.
	path = { color = Color3.fromRGB(165, 145, 120), material = Enum.Material.Slate },
	sign = { color = Color3.fromRGB(150, 105, 70), material = Enum.Material.WoodPlanks },
	signText = Color3.fromRGB(255, 236, 205),
}

-- Screen UI (grey-box: plain panels, readable on a phone).
Theme.UI = {
	font = Enum.Font.GothamBold,
	text = Color3.fromRGB(245, 247, 250),
	textShadow = Color3.fromRGB(20, 24, 32),
	panel = Color3.fromRGB(25, 32, 45),
	panelTransparency = 0.35,
	barBack = Color3.fromRGB(45, 55, 72),
	warmth = Color3.fromRGB(255, 160, 60),
	warmthLow = Color3.fromRGB(120, 180, 255),
	pack = Color3.fromRGB(205, 120, 75),
	coins = Color3.fromRGB(255, 215, 90),
	alert = Color3.fromRGB(255, 120, 90),
	good = Color3.fromRGB(150, 230, 140),
	warn = Color3.fromRGB(255, 200, 90),
	bars = Color3.fromRGB(255, 185, 110),
	marker = Color3.fromRGB(255, 170, 80),
	frost = Color3.fromRGB(200, 225, 255),
	devPanel = Color3.fromRGB(90, 30, 110),
}

-- The screen's mood (client only), by Logic/Warmth.mood: clear and amber when
-- warm, bluer and foggier the deeper you are in the cold.
Theme.Mood = {
	warm = { tint = Color3.fromRGB(255, 238, 220), saturation = 0.05, brightness = 0.02, density = 0.25 },
	cold1 = { tint = Color3.fromRGB(228, 238, 255), saturation = -0.08, brightness = 0, density = 0.32 },
	cold2 = { tint = Color3.fromRGB(210, 226, 255), saturation = -0.16, brightness = -0.01, density = 0.4 },
	cold3 = { tint = Color3.fromRGB(194, 214, 255), saturation = -0.25, brightness = -0.03, density = 0.48 },
	atmosphereColor = Color3.fromRGB(200, 215, 235),
	seconds = 1.2, -- how long a change of mood takes
}

-- Sound ids such as "rbxassetid://123". An empty string means "no sound yet".
Theme.Sounds = {
	swing = "",
	pop = "",
	sell = "",
	upgrade = "",
	warning = "",
	blackout = "",
}

return Theme
