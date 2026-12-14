--!strict
-- Builds the fixed world when the server starts (grey-box for build step 1):
--
--   Workspace.Town        ground, spawn, the Great Hearth (sell bars) with a board
--                         above it explaining the loop, a path from the Hearth to
--                         each camp, the town warm zone
--   Workspace.ClaimSlots  Slot1..Slot6: rock shell, Ancient Ice, a frozen face, camp warm
--                         zone, the camp's Forge (smelts ore into bars) and Workbench
--                         (upgrades), and a sign at the camp's edge naming its owner
--                         (ClaimService writes the name)
--   Workspace.Claims      empty; live blocks of each claim go here
--   Workspace.Heaters     empty; placed heaters go here (HeaterService)
--
-- A claim's frozen face stands in for its blocks until a player claims the slot.
--
-- With streaming on, far-away parts may not exist on a client, so the folders
-- carry the positions the HUD's markers need as attributes (folders always
-- replicate): Town.HearthPosition and ClaimSlots.SlotN.ForgePosition /
-- WorkbenchPosition / CampPosition. Warm zones carry a Kind attribute: Town,
-- Camp or Heater.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Theme = require(ReplicatedStorage.Shared.Theme)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local ClaimGeometry = require(script.Parent.ClaimGeometry)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

local TownBuilder = {}

local HEARTH_SIZE = Vector3.new(10, 8, 10)
local TOWN_WARM_HEIGHT = 60
local FORGE_SIZE = Vector3.new(10, 8, 8) -- width, height, depth (mouth on the front)
local SIGN_MAX_DISTANCE = 70
local BOARD_MAX_DISTANCE = 160 -- the Hearth's board reads from every camp
local PATH_WIDTH = 8
local PATH_FROM_CENTRE = 7 -- studs: paths start just outside the Hearth
local CAMP_SIGN_OUT = 36 -- studs in front of the face: just past the camp's warm zone

local function makePart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape -- before Size, so the shape change can't resize it
	end
	for key, value in props do
		if key ~= "Shape" then
			(part :: any)[key] = value
		end
	end
	return part
end

local function styled(look: { color: Color3, material: Enum.Material }, props: { [string]: any }): Part
	props.Color = look.color
	props.Material = look.material
	return makePart(props)
end

-- Invisible volume used only for "am I warm?" checks.
local function warmZone(name: string, kind: string, props: { [string]: any }): Part
	props.Name = name
	props.Transparency = 1
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	props.CastShadow = false
	local part = makePart(props)
	part:SetAttribute("Kind", kind)
	CollectionService:AddTag(part, "WarmZone")
	return part
end

-- A cylinder standing upright (Roblox cylinders run along their X axis).
local function uprightCylinderCFrame(position: Vector3): CFrame
	return CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
end

local function freshFolder(name: string): Folder
	local old = Workspace:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = Workspace
	return folder
end

local function buildTown(config: any)
	local town = freshFolder("Town")
	local radius = config.World.groundRadius

	styled(Theme.World.ground, {
		Name = "Ground",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4, radius * 2, radius * 2),
		CFrame = uprightCylinderCFrame(Vector3.new(0, -2, 0)),
	}).Parent = town

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.5, -30)
	spawn.Color = Theme.World.spawn.color
	spawn.Material = Theme.World.spawn.material
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = town

	local hearth = styled(Theme.World.hearth, {
		Name = "GreatHearth",
		Size = HEARTH_SIZE,
		CFrame = CFrame.new(0, HEARTH_SIZE.Y / 2, 0),
	})
	local light = Instance.new("PointLight")
	light.Color = Theme.World.hearthLight
	light.Range = 40
	light.Brightness = 2
	light.Parent = hearth
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Sell bars"
	prompt.ObjectText = "Great Hearth"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = hearth
	CollectionService:AddTag(prompt, "SellPrompt")
	hearth.Parent = town
	town:SetAttribute("HearthPosition", hearth.Position + Vector3.new(0, HEARTH_SIZE.Y / 2, 0))

	-- The board above the Hearth: what it's for and the loop in four steps.
	-- Sized in studs, like the Forge's sign, and readable from every camp.
	local board = Instance.new("BillboardGui")
	board.Name = "Board"
	board.Size = UDim2.fromScale(20, 9)
	board.StudsOffset = Vector3.new(0, HEARTH_SIZE.Y / 2 + 10, 0) -- clear of the "Sell bars" marker
	board.MaxDistance = BOARD_MAX_DISTANCE
	board.LightInfluence = 0
	board.Parent = hearth
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Theme.UI.panel
	back.BackgroundTransparency = Theme.UI.panelTransparency
	back.BorderSizePixel = 0
	back.Parent = board
	local roundness = Instance.new("UICorner")
	roundness.CornerRadius = UDim.new(0.08, 0)
	roundness.Parent = back
	local title, lines = LoopText.hearthBoard()
	local rowHeight = 1 / (#lines + 1.5)
	local function boardLine(name: string, text: string, top: number, height: number, font: Enum.Font, color: Color3)
		local label = Instance.new("TextLabel")
		label.Name = name
		label.Position = UDim2.fromScale(0.05, top)
		label.Size = UDim2.fromScale(0.9, height)
		label.BackgroundTransparency = 1
		label.Font = font
		label.TextScaled = true
		label.TextColor3 = color
		label.TextStrokeTransparency = 0.5
		label.TextXAlignment = if name == "Title" then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		label.Text = text
		label.Parent = back
	end
	boardLine("Title", title, 0.03, rowHeight * 1.4, Enum.Font.GothamBold, Theme.UI.marker)
	for i, line in lines do
		boardLine(`Line{i}`, line, 0.03 + rowHeight * (i + 0.4), rowHeight * 0.85, Enum.Font.GothamBold, Theme.UI.text)
	end

	-- A packed path from the Hearth toward each camp, so the way home is clear.
	local pathEnd = config.World.ringApothem - CAMP_SIGN_OUT
	for slot = 1, config.World.claimCount do
		local angle = (slot - 1) * 2 * math.pi / config.World.claimCount
		local dir = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local length = pathEnd - PATH_FROM_CENTRE
		local middle = dir * (PATH_FROM_CENTRE + length / 2) + Vector3.new(0, 0.1, 0)
		styled(Theme.World.path, {
			Name = `PathToSlot{slot}`,
			Size = Vector3.new(PATH_WIDTH, 0.2, length),
			CFrame = CFrame.lookAt(middle, middle + dir),
			CastShadow = false,
		}).Parent = town
	end

	local warmRadius = config.World.ringApothem - 1
	warmZone("TownWarmZone", "Town", {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(TOWN_WARM_HEIGHT, warmRadius * 2, warmRadius * 2),
		CFrame = uprightCylinderCFrame(Vector3.new(0, TOWN_WARM_HEIGHT / 2, 0)),
	}).Parent = town
end

-- The camp Forge: a squat stone oven with a glowing mouth and a chimney.
-- Its prompt is tagged ForgePrompt (ForgeService hooks it) and carries the
-- slot number. The sign above it shows whose Forge it is and what it's doing.
local function buildForge(slot: number, origin: CFrame, folder: Folder, config: any)
	local base = ClaimGeometry.forgeCFrame(origin, config)
	local model = Instance.new("Model")
	model.Name = "Forge"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local body = styled(Theme.World.forge, {
		Name = "Body",
		Size = FORGE_SIZE,
		CFrame = base * CFrame.new(0, FORGE_SIZE.Y / 2, 0),
	})
	body.Parent = model
	model.PrimaryPart = body

	local mouth = makePart({
		Name = "Mouth",
		Size = Vector3.new(4, 3, 0.4),
		CFrame = base * CFrame.new(0, 2.5, -FORGE_SIZE.Z / 2 - 0.1),
		Color = Theme.World.forgeGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	})
	local glow = Instance.new("PointLight")
	glow.Color = Theme.World.forgeGlow
	glow.Range = 16
	glow.Brightness = 1.5
	glow.Parent = mouth
	mouth.Parent = model

	styled(Theme.World.forge, {
		Name = "Chimney",
		Size = Vector3.new(3, 6, 3),
		CFrame = base * CFrame.new(FORGE_SIZE.X / 2 - 2, FORGE_SIZE.Y + 3, FORGE_SIZE.Z / 2 - 2),
	}).Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ForgePrompt"
	prompt.ActionText = "Use Forge"
	prompt.ObjectText = "Forge"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Slot", slot)
	prompt.Parent = body
	CollectionService:AddTag(prompt, "ForgePrompt")

	-- Sized in studs so it shrinks with distance like a real sign.
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromScale(10, 3)
	sign.StudsOffset = Vector3.new(0, FORGE_SIZE.Y / 2 + 3, 0)
	sign.MaxDistance = SIGN_MAX_DISTANCE
	sign.LightInfluence = 0
	sign.Parent = body
	local rows = {
		{ name = "Title", top = 0, height = 0.45, font = Enum.Font.GothamBold, text = "Forge" },
		{ name = "Status", top = 0.45, height = 0.55, font = Enum.Font.Gotham, text = "Free camp" },
	}
	for _, row in rows do
		local label = Instance.new("TextLabel")
		label.Name = row.name
		label.Position = UDim2.fromScale(0, row.top)
		label.Size = UDim2.fromScale(1, row.height)
		label.BackgroundTransparency = 1
		label.Font = row.font
		label.TextScaled = true
		label.TextColor3 = Theme.UI.text
		label.TextStrokeTransparency = 0.4
		label.Text = row.text
		label.Parent = sign
	end

	model.Parent = folder
	folder:SetAttribute("ForgePosition", body.Position + Vector3.new(0, FORGE_SIZE.Y / 2, 0))
end

-- The camp Workbench: a plank table with a tool board. Its prompt is tagged
-- WorkbenchPrompt (UpgradeService hooks it) and carries the slot number.
local function buildWorkbench(slot: number, origin: CFrame, folder: Folder, config: any)
	local base = ClaimGeometry.workbenchCFrame(origin, config)
	local model = Instance.new("Model")
	model.Name = "Workbench"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local wood = Theme.World.workbench

	local top = styled(wood, {
		Name = "Top",
		Size = Vector3.new(9, 1, 5),
		CFrame = base * CFrame.new(0, 3.5, 0),
	})
	top.Parent = model
	model.PrimaryPart = top
	for _, side in { -1, 1 } do
		styled(wood, {
			Name = if side < 0 then "LeftLeg" else "RightLeg",
			Size = Vector3.new(1, 3, 4),
			CFrame = base * CFrame.new(side * 3.8, 1.5, 0),
		}).Parent = model
	end
	styled(wood, {
		Name = "ToolBoard",
		Size = Vector3.new(9, 5, 0.6),
		CFrame = base * CFrame.new(0, 6.5, 2.2),
	}).Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "WorkbenchPrompt"
	prompt.ActionText = "Upgrade"
	prompt.ObjectText = "Workbench"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Slot", slot)
	prompt.Parent = top
	CollectionService:AddTag(prompt, "WorkbenchPrompt")

	model.Parent = folder
	folder:SetAttribute("WorkbenchPosition", top.Position)
end

-- The sign at the edge of each camp, facing town: whose camp it is. A gate
-- you walk under on the path from town. Text on both faces; ClaimService
-- writes the owner's name.
local function buildCampSign(origin: CFrame, folder: Folder)
	local base = origin * CFrame.new(0, 0, CAMP_SIGN_OUT)
	local model = Instance.new("Model")
	model.Name = "CampSign"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for _, side in { -1, 1 } do
		styled(Theme.World.sign, {
			Name = if side < 0 then "LeftPost" else "RightPost",
			Size = Vector3.new(0.8, 9.5, 0.8),
			CFrame = base * CFrame.new(side * 5.5, 4.75, 0),
		}).Parent = model
	end
	local board = styled(Theme.World.sign, {
		Name = "Board",
		Size = Vector3.new(13, 3, 0.5),
		CFrame = base * CFrame.new(0, 8, 0), -- bottom at 6.5: walk under it like a gate
	})
	board.Parent = model
	model.PrimaryPart = board
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local surface = Instance.new("SurfaceGui")
		surface.Name = `Text{face.Name}`
		surface.Face = face
		surface.LightInfluence = 0
		surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surface.PixelsPerStud = 40
		surface.Parent = board
		local label = Instance.new("TextLabel")
		label.Name = "Owner"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = Theme.World.signText
		label.Text = LoopText.campSign(nil)
		label.Parent = surface
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.PaddingLeft = UDim.new(0.04, 0)
		pad.PaddingRight = UDim.new(0.04, 0)
		pad.Parent = label
	end
	model.Parent = folder
end

local function buildSlot(slot: number, parent: Folder, config: any)
	local g = config.Grid
	local b = g.blockSize
	local width, height, depth = g.width * b, g.height * b, g.depth * b
	local t = config.World.shellThickness
	local origin = ClaimGeometry.slotOrigin(slot, config)

	local folder = Instance.new("Folder")
	folder.Name = `Slot{slot}`

	-- Rock shell around the grid. Slabs run past the Ancient Ice at the back.
	local shellDepth = depth + b
	local shellMidZ = -shellDepth / 2
	local rock = Theme.World.rock
	styled(rock, {
		Name = "Floor",
		Size = Vector3.new(width + 2 * t, b, shellDepth),
		CFrame = origin * CFrame.new(0, -b / 2, shellMidZ),
	}).Parent = folder
	styled(rock, {
		Name = "Top",
		Size = Vector3.new(width + 2 * t, b, shellDepth),
		CFrame = origin * CFrame.new(0, height + b / 2, shellMidZ),
	}).Parent = folder
	for _, side in { -1, 1 } do
		styled(rock, {
			Name = if side < 0 then "Left" else "Right",
			Size = Vector3.new(t, height + 2 * b, shellDepth),
			CFrame = origin * CFrame.new(side * (width + t) / 2, height / 2, shellMidZ),
		}).Parent = folder
	end

	styled(Theme.World.ancientIce, {
		Name = "AncientIce",
		Size = Vector3.new(width, height, b),
		CFrame = origin * CFrame.new(0, height / 2, -(depth + b / 2)),
	}).Parent = folder

	styled(Theme.World.frozenFace, {
		Name = "FrozenFace",
		Size = Vector3.new(width, height, b),
		CFrame = origin * CFrame.new(0, height / 2, -b / 2),
	}).Parent = folder

	-- From warmOutsideBlocks in front of the face to warmDepthBlocks into the wall.
	local outside = config.Camp.warmOutsideBlocks * b
	local inside = config.Camp.warmDepthBlocks * b
	warmZone("CampWarmZone", "Camp", {
		Size = Vector3.new(width, height, outside + inside),
		CFrame = origin * CFrame.new(0, height / 2, (outside - inside) / 2),
	}).Parent = folder

	buildForge(slot, origin, folder, config)
	buildWorkbench(slot, origin, folder, config)
	buildCampSign(origin, folder)
	folder:SetAttribute("CampPosition", ClaimGeometry.campSpawnCFrame(origin, config).Position)
	-- The Supply Cabin's door, for the HUD marker (the cabin itself is built by ExploreService).
	folder:SetAttribute("CabinPosition", (ClaimGeometry.cabinFrontCFrame(origin, config) * CFrame.new(0, 4, 0)).Position)
	folder.Parent = parent
end

local function registerChecks(config: any)
	SelfCheck.add("cell ⇄ world round trip", function()
		local cases = {
			{ 1, 0, 0, 0 },
			{ 1, 23, 19, 79 },
			{ 1, 5, 7, 11 },
			{ 4, 5, 7, 11 },
		}
		for _, case in cases do
			local slot, x, y, z = case[1], case[2], case[3], case[4]
			local origin = ClaimGeometry.slotOrigin(slot, config)
			local cf = ClaimGeometry.cellCFrame(origin, x, y, z, config)
			local x2, y2, z2 = ClaimGeometry.worldToCell(origin, cf.Position, config)
			assert(
				x2 == x and y2 == y and z2 == z,
				`slot {slot} ({x},{y},{z}) came back as ({x2},{y2},{z2})`
			)
		end
	end)

	SelfCheck.add("six claim slots exist", function()
		local slots = Workspace:FindFirstChild("ClaimSlots")
		assert(slots, "Workspace.ClaimSlots is missing")
		for slot = 1, config.World.claimCount do
			assert(slots:FindFirstChild(`Slot{slot}`), `Slot{slot} is missing`)
		end
	end)

	SelfCheck.add("exactly one sell prompt", function()
		local count = #CollectionService:GetTagged("SellPrompt")
		assert(count == 1, `found {count}`)
	end)

	SelfCheck.add("one Forge prompt per camp", function()
		local slotsSeen = {}
		for _, prompt in CollectionService:GetTagged("ForgePrompt") do
			local slot = prompt:GetAttribute("Slot")
			assert(type(slot) == "number", `{prompt:GetFullName()} has no Slot`)
			assert(not slotsSeen[slot], `two Forges for Slot{slot}`)
			slotsSeen[slot] = true
		end
		for slot = 1, config.World.claimCount do
			assert(slotsSeen[slot], `Slot{slot} has no Forge`)
		end
	end)

	SelfCheck.add("one Workbench prompt per camp", function()
		local slotsSeen = {}
		for _, prompt in CollectionService:GetTagged("WorkbenchPrompt") do
			local slot = prompt:GetAttribute("Slot")
			assert(type(slot) == "number" and not slotsSeen[slot], `bad Workbench prompt {prompt:GetFullName()}`)
			slotsSeen[slot] = true
		end
		for slot = 1, config.World.claimCount do
			assert(slotsSeen[slot], `Slot{slot} has no Workbench`)
		end
	end)

	SelfCheck.add("seven warm zones (plus heaters)", function()
		local count = 0
		for _, zone in CollectionService:GetTagged("WarmZone") do
			if zone:GetAttribute("Kind") ~= "Heater" then
				count += 1
			end
		end
		assert(count == 1 + config.World.claimCount, `found {count}`)
	end)

	SelfCheck.add("every camp has a sign, a path and a CampPosition", function()
		local town = Workspace:FindFirstChild("Town")
		assert(town, "no Town folder")
		for slot = 1, config.World.claimCount do
			local folder = Workspace.ClaimSlots[`Slot{slot}`]
			assert(folder:FindFirstChild("CampSign"), `Slot{slot} has no CampSign`)
			assert(typeof(folder:GetAttribute("CampPosition")) == "Vector3", `Slot{slot} has no CampPosition`)
			assert(town:FindFirstChild(`PathToSlot{slot}`), `no path to Slot{slot}`)
		end
		local hearth = town:FindFirstChild("GreatHearth")
		assert(hearth and hearth:FindFirstChild("Board"), "the Great Hearth has no board")
	end)

	SelfCheck.add("paths stop short of every camp's warm zone", function()
		-- A path that ran into a camp would sit under the camp's Forge or Workbench.
		local campEdge = config.World.ringApothem - config.Camp.warmOutsideBlocks * config.Grid.blockSize
		assert(config.World.ringApothem - CAMP_SIGN_OUT < campEdge, "paths reach into the camps")
	end)
end

function TownBuilder.build(config: any)
	buildTown(config)

	local slots = freshFolder("ClaimSlots")
	for slot = 1, config.World.claimCount do
		buildSlot(slot, slots, config)
	end

	freshFolder("Claims")
	freshFolder("Heaters")
	freshFolder("Cabins")
	registerChecks(config)
end

return TownBuilder
