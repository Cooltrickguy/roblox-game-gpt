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
}

-- Sound ids such as "rbxassetid://123". An empty string means "no sound yet".
Theme.Sounds = {
	swing = "",
	pop = "",
	sell = "",
	warning = "",
	blackout = "",
}

return Theme
