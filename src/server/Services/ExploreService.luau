--!strict
-- Exploring deeper: the Supply Cabin in every claim, and a reward for each new
-- band reached. The rules are in Logic/Explore; the numbers in Config.Cabin
-- and Config.Milestones.
--
-- The Supply Cabin is a box of wooden blocks (Config.Cells.Cabin) at the end
-- of Snowpack, straight in from the camp. Its blocks can't be mined. It starts
-- frozen; when a heater's warmth reaches it, it thaws for good (moving the
-- heater away doesn't freeze it again). Searching it once (its "Search" prompt)
-- pays Config.Cabin.rewardCoins and opens upgrade levels 4 and 5.
--
-- The first time the player mines into each deeper band they get a free
-- carried heater, or Config.Milestones.limitCoins at the heater limit. Saves
-- that are already deep get their rewards when they load.
--
-- Badges (Config.Badges) are awarded for the first heater, thawing the cabin
-- and reaching each band; an id of 0 means the badge isn't made yet and is
-- skipped.
--
-- Published for the client: Cabin ("frozen", "thawed" or "searched").
-- The cabin's door, lamp, sign and prompt are in Workspace.Cabins.SlotN.

local BadgeService = game:GetService("BadgeService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Explore = require(ReplicatedStorage.Shared.Logic.Explore)
local WorldGen = require(ReplicatedStorage.Shared.Logic.WorldGen)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local DataService = require(script.Parent.DataService)
local ClaimService = require(script.Parent.ClaimService)
local EconomyService = require(script.Parent.EconomyService)
local HeaterService = require(script.Parent.HeaterService)
local UpgradeService = require(script.Parent.UpgradeService)
local ClaimGeometry = require(script.Parent.Parent.World.ClaimGeometry)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

local ExploreService = {}

local DIMS = Config.Grid
local C = Config.Cabin
local STATES = { frozen = true, thawed = true, searched = true }
local BAND_BADGES: { [number]: string } = { [2] = "blueIce", [3] = "deepIce" }
local SIGN_MAX_DISTANCE = 48 -- studs: about 8 blocks, so the sign shows through the ice as you dig close
local LOAD_NOTIFY_DELAY = 4 -- seconds: give the HUD time to start before rewards on join are announced

local modelsBySlot: { [number]: Model } = {}

local function deepestBand(data: DataService.PlayerData): number
	return WorldGen.bandIndexAt(math.clamp(data.deepest, 0, DIMS.depth - 1), Config)
end
local slotOf: { [Player]: number } = {}

local function notify(player: Player, text: string, kind: string, delay: number?)
	if delay then
		task.delay(delay, function()
			if player.Parent then
				Remotes.get("Notify"):FireClient(player, text, kind)
			end
		end)
	else
		Remotes.get("Notify"):FireClient(player, text, kind)
	end
end

local function award(player: Player, key: string)
	local id = (Config.Badges :: any)[key]
	if type(id) ~= "number" or id == 0 then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			BadgeService:AwardBadgeAsync(player.UserId, id)
		end)
		if not ok then
			warn(`[ExploreService] Couldn't award badge {key} to {player.Name}: {err}`)
		end
	end)
end

local function decor(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false -- mining rays pass through to the blocks behind
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	return p
end

-- The door, lamp, sign and prompt. The walls are the claim's own blocks.
local function buildModel(claim: ClaimService.Claim)
	local front = ClaimGeometry.cabinFrontCFrame(claim.origin, Config)
	local size = ClaimGeometry.cabinSize(Config)

	local model = Instance.new("Model")
	model.Name = `Slot{claim.slot}`
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Slot", claim.slot)

	decor({
		Name = "Door",
		Size = Vector3.new(4, 7, 0.4),
		CFrame = front * CFrame.new(0, 3.5, -0.2),
	}).Parent = model

	local lamp = decor({
		Name = "Lamp",
		Size = Vector3.new(1.2, 1.2, 0.8),
		CFrame = front * CFrame.new(0, 8.6, -0.4),
	})
	local light = Instance.new("PointLight")
	light.Color = Theme.World.cabinLamp
	light.Range = 18
	light.Brightness = 1.4
	light.Parent = lamp
	lamp.Parent = model

	-- Sized in studs. Always on top, so it shows through the ice once you dig near.
	local signAnchor = decor({
		Name = "SignAnchor",
		Size = Vector3.one,
		Transparency = 1,
		CFrame = front * CFrame.new(0, size.Y - 4, -1),
	})
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromScale(14, 4)
	sign.MaxDistance = SIGN_MAX_DISTANCE
	sign.AlwaysOnTop = true
	sign.LightInfluence = 0
	sign.Parent = signAnchor
	local rows = {
		{ name = "Title", top = 0, height = 0.45, font = Enum.Font.GothamBold },
		{ name = "Status", top = 0.45, height = 0.55, font = Enum.Font.Gotham },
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
		label.Parent = sign
	end
	signAnchor.Parent = model

	-- From the middle of the cabin, so it can be searched from any side.
	local centre = decor({
		Name = "Centre",
		Size = Vector3.one,
		Transparency = 1,
		CFrame = front * CFrame.new(0, size.Y / 2, size.Z / 2),
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CabinPrompt"
	prompt.ActionText = "Search"
	prompt.ObjectText = "Supply Cabin"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = C.promptReach
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt:SetAttribute("Slot", claim.slot)
	prompt.Parent = centre
	CollectionService:AddTag(prompt, "CabinPrompt")
	prompt.Triggered:Connect(function(player)
		ExploreService.search(player, claim.slot)
	end)
	centre.Parent = model

	model.Parent = Workspace:FindFirstChild("Cabins")
	modelsBySlot[claim.slot] = model
end

-- Matches the door, lamp, sign and prompt to the cabin's state.
local function showState(slot: number, state: string)
	local model = modelsBySlot[slot]
	if model == nil then
		return
	end
	local open = state ~= "frozen"
	local door = model:FindFirstChild("Door") :: BasePart
	local look = if open then Theme.World.cabinDoor else Theme.Cells[Config.Cells.Cabin]
	door.Color = look.color
	door.Material = look.material

	local lamp = model:FindFirstChild("Lamp") :: BasePart
	lamp.Color = if open then Theme.World.cabinLamp else Theme.Cells[Config.Cells.Cabin].color
	lamp.Material = if open then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local light = lamp:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = open
	end

	local title, status = string.match(LoopText.cabinSign(state), "^(.-)\n(.*)$")
	local sign = (model :: any).SignAnchor.Sign
	sign.Title.Text = title or ""
	sign.Status.Text = status or ""

	local prompt = (model :: any).Centre.CabinPrompt :: ProximityPrompt
	prompt.Enabled = state == "thawed"
end

local function setState(player: Player, data: DataService.PlayerData, state: string)
	data.cabin = state
	player:SetAttribute("Cabin", state)
	local claim = ClaimService.getClaimOf(player)
	if claim then
		ClaimService.setCabinOpen(claim, state ~= "frozen")
		showState(claim.slot, state)
	end
end

-- Thaws the cabin if one of the player's heaters reaches it.
local function checkThaw(player: Player, delay: number?)
	local data = DataService.getData(player)
	if data == nil or data.cabin ~= "frozen" then
		return
	end
	if Explore.cabinReached(DIMS, data.heaters, Config) then
		setState(player, data, "thawed")
		notify(player, LoopText.cabinThawed(), "good", delay)
		award(player, "cabin") -- "Thawed the Cabin"
	end
end

function ExploreService.search(player: Player, slot: number)
	local claim = ClaimService.getClaimBySlot(slot)
	if claim == nil then
		return
	end
	if claim.owner ~= player then
		notify(player, LoopText.cabinNotYours(claim.owner.DisplayName), "info")
		return
	end
	local data = DataService.getData(player)
	if data == nil or data.cabin ~= "thawed" then
		return
	end
	setState(player, data, "searched")
	EconomyService.addCoins(player, C.rewardCoins)
	UpgradeService.refresh(player)
	notify(player, LoopText.cabinSearched(C.rewardCoins), "good")
end

-- Rewards each band reached since the last reward: a free heater, or coins
-- at the heater limit.
local function checkMilestones(player: Player, delay: number?)
	local data = DataService.getData(player)
	if data == nil then
		return
	end
	for _, reached in Explore.bandsToReward(data.bandsRewarded, deepestBand(data)) do
		local reward = Explore.milestoneReward(#data.heaters, data.heaterStock, Config)
		if reward == "heater" then
			HeaterService.giveHeater(player)
		else
			EconomyService.addCoins(player, Config.Milestones.limitCoins)
		end
		data.bandsRewarded = reached
		notify(player, LoopText.milestone(Config.Bands[reached].name, reward, Config.Milestones.limitCoins), "good", delay)
		local badge = BAND_BADGES[reached]
		if badge then
			award(player, badge)
		end
	end
end

-- Studio only (DEV panel): thaw the cabin without a heater.
function ExploreService.devThaw(player: Player)
	local data = DataService.getData(player)
	if data and data.cabin == "frozen" then
		setState(player, data, "thawed")
		notify(player, LoopText.cabinThawed(), "good")
	end
end

-- Studio only (DEV panel): freeze the cabin again and forget the depth
-- reached, so digging down earns the rewards again. Levels already bought
-- are kept, as for a real save.
function ExploreService.devReset(player: Player)
	local data = DataService.getData(player)
	if data then
		data.bandsRewarded = 1
		data.deepest = 0
		setState(player, data, "frozen")
		UpgradeService.refresh(player)
	end
end

local function onLoaded(player: Player, data: DataService.PlayerData)
	local claim = ClaimService.getClaimOf(player)
	if claim == nil then
		return
	end
	if not STATES[data.cabin] then
		data.cabin = "frozen"
	end
	if type(data.bandsRewarded) ~= "number" or data.bandsRewarded < 1 then
		data.bandsRewarded = 1
	end
	slotOf[player] = claim.slot
	buildModel(claim)
	setState(player, data, data.cabin)
	checkThaw(player, LOAD_NOTIFY_DELAY)
	checkMilestones(player, LOAD_NOTIFY_DELAY)
end

local function onBeforeRelease(player: Player)
	local slot = slotOf[player]
	slotOf[player] = nil
	local model = slot and modelsBySlot[slot]
	if slot and model then
		modelsBySlot[slot] = nil
		model:Destroy()
	end
end

local function registerChecks()
	SelfCheck.add("the Supply Cabin is built and its state is published", function(player)
		local data = DataService.getData(player)
		local slot = slotOf[player]
		assert(data and slot, "no data or claim")
		assert(STATES[data.cabin], `cabin state is {data.cabin}`)
		assert(player:GetAttribute("Cabin") == data.cabin, "Cabin attribute is wrong")
		local model = modelsBySlot[slot]
		assert(model and model.Parent, "no cabin model")
		local prompt = (model :: any).Centre.CabinPrompt :: ProximityPrompt
		assert(prompt.Enabled == (data.cabin == "thawed"), "the Search prompt is on in the wrong state")
		local position = Workspace.ClaimSlots[`Slot{slot}`]:GetAttribute("CabinPosition")
		assert(typeof(position) == "Vector3", "no CabinPosition attribute")
	end)

	SelfCheck.add("the cabin can be searched from in front of its door", function(player)
		local claim = ClaimService.getClaimOf(player)
		assert(claim, "player has no claim")
		-- Standing in the cell in front of the door, on the floor.
		local front = ClaimGeometry.cabinFrontCFrame(claim.origin, Config)
		local standing = (front * CFrame.new(0, 3, -DIMS.blockSize / 2)).Position
		local centre = (front * CFrame.new(0, ClaimGeometry.cabinSize(Config).Y / 2, ClaimGeometry.cabinSize(Config).Z / 2)).Position
		assert((standing - centre).Magnitude <= C.promptReach, "the Search prompt doesn't reach the door")
	end)

	SelfCheck.add("depth rewards are up to date", function(player)
		local data = DataService.getData(player)
		assert(data, "no data")
		assert(data.bandsRewarded == deepestBand(data), "a band wasn't rewarded")
	end)
end

function ExploreService.start()
	DataService.onLoaded(onLoaded)
	DataService.onBeforeRelease(onBeforeRelease)
	HeaterService.onPlaced(function(player, _index, payment)
		if payment == "free" then
			award(player, "firstHeater")
		end
		checkThaw(player)
	end)
	UpgradeService.onDepth(function(player)
		checkMilestones(player)
	end)
	registerChecks()
end

return ExploreService
