--!strict
-- Heaters: small fires a player places in their own tunnels. Each one warms a
-- ball of Config.Heaters.radiusBlocks around it (a warm zone, Kind "Heater")
-- and thaws the ice there: thawed blocks look like wet dark stone and need
-- fewer hits (Config.Mining.thawHitMultiplier).
--
-- PlaceHeater (the HUD button) puts one in the cell the player stands in. It
-- uses a carried heater first, then the free first heater, then buys one
-- (coins + Emberstone bars). Each heater's "Pick up" prompt returns it to the
-- owner's stock, to place again for free. The rules are in Logic/Heaters.
--
-- The outer face glows amber in front of each heater, however deep, so the
-- town sees every operation grow (Logic/Heaters.faceGlow).
--
-- Saved: the heater cells, the carried stock and whether the free one is used.
-- Published for the HUD: HeaterStock, HeatersPlaced, FreeHeaterUsed, and
-- HeaterSpot: why a heater can't go where the player stands ("" if it can).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Grid = require(ReplicatedStorage.Shared.Logic.Grid)
local Heaters = require(ReplicatedStorage.Shared.Logic.Heaters)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local DataService = require(script.Parent.DataService)
local ClaimService = require(script.Parent.ClaimService)
local EconomyService = require(script.Parent.EconomyService)
local ClaimGeometry = require(script.Parent.Parent.World.ClaimGeometry)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

local HeaterService = {}

local DIMS = Config.Grid
local BLOCK = DIMS.blockSize
local H = Config.Heaters
local COST_BARS: { [string]: number } = H.costBars :: any

-- Heater models by slot and cell. slotOf remembers each owner's slot for
-- release, when the claim is already gone.
local SPOT_SECONDS = 0.3

local modelsBySlot: { [number]: { [number]: Model } } = {}
local slotOf: { [Player]: number } = {}
local placedCallbacks: { (Player, number, string) -> () } = {}

local function notify(player: Player, text: string, kind: string)
	Remotes.get("Notify"):FireClient(player, text, kind)
end

local function heaterCells(claim: ClaimService.Claim): { number }
	local data = DataService.getData(claim.owner)
	return if data then data.heaters else {}
end

local function isThawed(claim: ClaimService.Claim, index: number): boolean
	return Heaters.isThawed(DIMS, index, heaterCells(claim), Config)
end

local function isGlowing(claim: ClaimService.Claim, index: number): boolean
	return Heaters.faceGlow(DIMS, index, heaterCells(claim), Config)
end

local function restyle(claim: ClaimService.Claim, cell: number)
	ClaimService.restyleCell(claim, cell) -- through ClaimService, so an open Supply Cabin stays warm
end

-- Re-colours the exposed blocks around a heater that was placed or picked up,
-- and the face cells in front of it.
local function restyleNear(claim: ClaimService.Claim, index: number)
	for _, cell in Heaters.cellsNear(DIMS, index, Config) do
		restyle(claim, cell)
	end
	for _, cell in Heaters.faceCellsNear(DIMS, index, Config) do
		restyle(claim, cell)
	end
end

local function publish(player: Player)
	local data = DataService.getData(player)
	if data then
		player:SetAttribute("HeaterStock", data.heaterStock)
		player:SetAttribute("HeatersPlaced", #data.heaters)
		player:SetAttribute("FreeHeaterUsed", data.freeHeaterUsed)
	end
end

local function slotFolder(slot: number): Folder
	local root = Workspace:FindFirstChild("Heaters") :: Folder
	local folder = root:FindFirstChild(`Slot{slot}`)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = `Slot{slot}`
		folder.Parent = root
	end
	return folder :: Folder
end

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false -- never blocks a one-block tunnel
	p.CanQuery = false -- mining rays pass through to the blocks behind
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape
	end
	for key, value in props do
		if key ~= "Shape" then
			(p :: any)[key] = value
		end
	end
	return p
end

local function buildModel(claim: ClaimService.Claim, index: number)
	local x, y, z = Grid.coords(DIMS, index)
	local centre = ClaimGeometry.cellCFrame(claim.origin, x, y, z, Config)
	local floor = centre * CFrame.new(0, -BLOCK / 2, 0)

	local model = Instance.new("Model")
	model.Name = tostring(index)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Slot", claim.slot)
	model:SetAttribute("Cell", index)

	part({
		Name = "Base",
		Size = Vector3.new(3, 0.6, 3),
		CFrame = floor * CFrame.new(0, 0.3, 0),
		Color = Theme.World.heaterBase.color,
		Material = Theme.World.heaterBase.material,
	}).Parent = model
	local body = part({
		Name = "Body",
		Size = Vector3.new(2.2, 2.6, 2.2),
		CFrame = floor * CFrame.new(0, 1.9, 0),
		Color = Theme.World.heaterBody.color,
		Material = Theme.World.heaterBody.material,
	})
	body.Parent = model
	model.PrimaryPart = body
	local glow = part({
		Name = "Glow",
		Size = Vector3.new(1.6, 1, 1.6),
		CFrame = floor * CFrame.new(0, 3.7, 0),
		Color = Theme.World.heaterGlow,
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	local light = Instance.new("PointLight")
	light.Color = Theme.World.heaterGlow
	light.Range = 22
	light.Brightness = 1.6
	light.Parent = glow
	glow.Parent = model

	local zone = part({
		Name = "WarmZone",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * (2 * H.radiusBlocks * BLOCK),
		CFrame = centre,
		Transparency = 1,
		CastShadow = false,
	})
	zone:SetAttribute("Kind", "Heater")
	CollectionService:AddTag(zone, "WarmZone")
	zone.Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickUpPrompt"
	prompt.ActionText = "Pick up"
	prompt.ObjectText = "Heater"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	prompt.Triggered:Connect(function(player)
		HeaterService.pickUp(player, claim.slot, index)
	end)

	model.Parent = slotFolder(claim.slot)
	modelsBySlot[claim.slot] = modelsBySlot[claim.slot] or {}
	modelsBySlot[claim.slot][index] = model
end

local function livingRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- Whether a heater could go where the player stands. Returns the check's
-- result (ok, reason, payment) and the cell.
local function checkSpot(player: Player): (boolean, string?, string?, number?)
	local data = DataService.getData(player)
	local claim = ClaimService.getClaimOf(player)
	local root = livingRoot(player)
	if data == nil or claim == nil or root == nil then
		return false, "notInClaim", nil, nil
	end

	local index: number? = nil
	local supported, occupied = false, false
	local x, y, z = ClaimGeometry.worldToCell(claim.origin, root.Position, Config)
	if Grid.inBounds(DIMS, x, y, z) and claim.mined[Grid.index(DIMS, x, y, z)] then
		index = Grid.index(DIMS, x, y, z)
		supported = y == 0 or not claim.mined[Grid.index(DIMS, x, y - 1, z)]
		occupied = table.find(data.heaters, index) ~= nil
	end

	local ok, reason, payment = Heaters.placeCheck({
		inOwnClaim = index ~= nil,
		supported = supported,
		occupied = occupied,
		placed = #data.heaters,
		stock = data.heaterStock,
		freeAvailable = not data.freeHeaterUsed,
		coins = data.coins,
		bars = data.bars,
	}, Config)
	return ok, reason, payment, index
end

-- Places a heater in the cell the player is standing in.
function HeaterService.place(player: Player)
	local data = DataService.getData(player)
	local claim = ClaimService.getClaimOf(player)
	if data == nil or claim == nil then
		return
	end
	local ok, reason, payment, index = checkSpot(player)
	if not ok or index == nil then
		notify(player, LoopText.heaterRefused(reason or "notInClaim", Config), "warn")
		return
	end

	if payment == "stock" then
		data.heaterStock -= 1
	elseif payment == "free" then
		data.freeHeaterUsed = true
	else
		data.coins -= H.costCoins
		for oreId, count in COST_BARS do
			data.bars[oreId] -= count
		end
	end
	table.insert(data.heaters, index)
	buildModel(claim, index)
	restyleNear(claim, index)
	EconomyService.refreshAttributes(player)
	publish(player)
	notify(player, LoopText.heaterPlaced(payment or "buy"), "good")
	for _, callback in placedCallbacks do
		task.spawn(callback, player, index, payment or "buy")
	end
end

-- Hears about each heater placed: (player, cell, payment).
function HeaterService.onPlaced(callback: (Player, number, string) -> ())
	table.insert(placedCallbacks, callback)
end

-- A free heater for the player's stock (a depth reward). The caller checks
-- the limit first (Logic/Explore.milestoneReward).
function HeaterService.giveHeater(player: Player)
	local data = DataService.getData(player)
	if data then
		data.heaterStock += 1
		publish(player)
	end
end

function HeaterService.pickUp(player: Player, slot: number, index: number)
	local claim = ClaimService.getClaimBySlot(slot)
	if claim == nil then
		return
	end
	if claim.owner ~= player then
		notify(player, LoopText.heaterNotYours(claim.owner.DisplayName), "info")
		return
	end
	local data = DataService.getData(player)
	local at = data and table.find(data.heaters, index)
	if data == nil or at == nil then
		return
	end
	table.remove(data.heaters, at)
	data.heaterStock += 1
	local models = modelsBySlot[slot]
	local model = models and models[index]
	if model then
		models[index] = nil
		model:Destroy()
	end
	restyleNear(claim, index)
	publish(player)
	notify(player, LoopText.heaterPickedUp(), "good")
end

-- Studio only (DEV panel): the coins and bars for one heater.
function HeaterService.devGrant(player: Player)
	local data = DataService.getData(player)
	if data then
		data.coins += H.costCoins
		for oreId, count in COST_BARS do
			data.bars[oreId] = (data.bars[oreId] or 0) + count
		end
		EconomyService.refreshAttributes(player)
	end
end

local function onLoaded(player: Player, data: DataService.PlayerData)
	local claim = ClaimService.getClaimOf(player)
	if claim == nil then
		return
	end
	slotOf[player] = claim.slot

	-- Keep only heaters in mined cells, once each. Anything else goes back to stock.
	local kept: { number } = {}
	local dropped: { number } = {}
	for _, index in data.heaters do
		if type(index) == "number" and claim.mined[index] and not table.find(kept, index) and #kept < H.limit then
			table.insert(kept, index)
		else
			table.insert(dropped, index)
		end
	end
	data.heaters = kept
	data.heaterStock += #dropped

	for _, index in kept do
		buildModel(claim, index)
	end
	for _, index in dropped do
		if type(index) == "number" and Grid.inBounds(DIMS, Grid.coords(DIMS, index)) then
			restyleNear(claim, index)
		end
	end
	publish(player)
end

local function onBeforeRelease(player: Player)
	local slot = slotOf[player]
	slotOf[player] = nil
	if slot then
		modelsBySlot[slot] = nil
		local root = Workspace:FindFirstChild("Heaters")
		local folder = root and root:FindFirstChild(`Slot{slot}`)
		if folder then
			folder:Destroy()
		end
	end
end

local function registerChecks()
	SelfCheck.add("heater thaw radius matches its warm zone", function()
		local ballDiameter = 2 * H.radiusBlocks * BLOCK
		assert(ballDiameter > BLOCK, "warm ball smaller than a block")
	end)

	SelfCheck.add("placed heaters have models", function(player)
		local data = DataService.getData(player)
		local slot = slotOf[player]
		assert(data and slot, "no data or claim")
		local models = modelsBySlot[slot] or {}
		for _, index in data.heaters do
			assert(models[index], `heater at cell {index} has no model`)
		end
	end)
end

-- Keeps HeaterSpot up to date so the button can say why it won't work here.
local function watchSpots()
	task.spawn(function()
		while true do
			task.wait(SPOT_SECONDS)
			for player in slotOf do
				local ok, reason = pcall(function()
					local fits, why = checkSpot(player)
					return if fits then "" else why or ""
				end)
				if ok then
					player:SetAttribute("HeaterSpot", reason)
				end
			end
		end
	end)
end

function HeaterService.start()
	ClaimService.setThawCheck(isThawed)
	ClaimService.setGlowCheck(isGlowing)
	watchSpots()
	DataService.onLoaded(onLoaded)
	DataService.onBeforeRelease(onBeforeRelease)
	Remotes.get("PlaceHeater").OnServerEvent:Connect(HeaterService.place)
	registerChecks()
end

return HeaterService
