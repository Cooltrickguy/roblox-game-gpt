--!strict
-- Builds the fixed world when the server starts (grey-box for build step 1):
--
--   Workspace.Town        ground, spawn, the Great Hearth (sell ore), the town warm zone
--   Workspace.ClaimSlots  Slot1..Slot6: rock shell, Ancient Ice, a frozen face, camp warm zone
--   Workspace.Claims      empty; live blocks of each claim go here
--
-- A claim's frozen face stands in for its blocks until a player claims the slot.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Theme = require(ReplicatedStorage.Shared.Theme)
local ClaimGeometry = require(script.Parent.ClaimGeometry)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

local TownBuilder = {}

local HEARTH_SIZE = Vector3.new(10, 8, 10)
local TOWN_WARM_HEIGHT = 60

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
local function warmZone(name: string, props: { [string]: any }): Part
	props.Name = name
	props.Transparency = 1
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	props.CastShadow = false
	local part = makePart(props)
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
	prompt.ActionText = "Sell ore"
	prompt.ObjectText = "Great Hearth"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = hearth
	CollectionService:AddTag(prompt, "SellPrompt")
	hearth.Parent = town

	local warmRadius = config.World.ringApothem - 1
	warmZone("TownWarmZone", {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(TOWN_WARM_HEIGHT, warmRadius * 2, warmRadius * 2),
		CFrame = uprightCylinderCFrame(Vector3.new(0, TOWN_WARM_HEIGHT / 2, 0)),
	}).Parent = town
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
	warmZone("CampWarmZone", {
		Size = Vector3.new(width, height, outside + inside),
		CFrame = origin * CFrame.new(0, height / 2, (outside - inside) / 2),
	}).Parent = folder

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

	SelfCheck.add("seven warm zones", function()
		local count = #CollectionService:GetTagged("WarmZone")
		assert(count == 1 + config.World.claimCount, `found {count}`)
	end)
end

function TownBuilder.build(config: any)
	buildTown(config)

	local slots = freshFolder("ClaimSlots")
	for slot = 1, config.World.claimCount do
		buildSlot(slot, slots, config)
	end

	freshFolder("Claims")
	registerChecks(config)
end

return TownBuilder
