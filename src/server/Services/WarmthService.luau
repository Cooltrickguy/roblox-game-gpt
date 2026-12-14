--!strict
-- Warmth: the dig timer. It drains in the cold (faster in deeper bands, slower
-- with a better Coat) and refills inside any warm zone (the town, each camp,
-- every heater). At zero you black out: you lose half of each ore in your pack
-- and wake at your camp. With the Second Wind fork, the first time warmth hits
-- zero on a trip it refills instead; a trip starts again in your camp or town.
--
-- Also published, so the HUD can explain the cold: WarmZone (the warm zone's
-- Kind, or "" in the cold) and WarmthDrain (warmth lost per second right now,
-- 0 when warm). Dropping into the warning band sends a message once.
--
-- The server owns the real value and publishes it as player attributes:
-- Warmth (0..100) and Depth (z inside a claim, 0 elsewhere).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Warmth = require(ReplicatedStorage.Shared.Logic.Warmth)
local WorldGen = require(ReplicatedStorage.Shared.Logic.WorldGen)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local ClaimService = require(script.Parent.ClaimService)
local EconomyService = require(script.Parent.EconomyService)
local UpgradeService = require(script.Parent.UpgradeService)
local ClaimGeometry = require(script.Parent.Parent.World.ClaimGeometry)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

local WarmthService = {}

local MAX = Config.Warmth.max
local FADE_TO_BLACK_SECONDS = 0.4 -- matches the HUD's fade, so the move to camp is hidden

local warmthByPlayer: { [Player]: number } = {}
local secondWindReady: { [Player]: boolean } = {}
local warned: { [Player]: boolean } = {}

local function inZone(zone: Part, position: Vector3): boolean
	local rel = zone.CFrame:PointToObjectSpace(position)
	local half = zone.Size / 2
	if zone.Shape == Enum.PartType.Ball then
		return rel.Magnitude <= half.X
	elseif zone.Shape == Enum.PartType.Cylinder then
		-- Roblox cylinders run along their X axis.
		return math.abs(rel.X) <= half.X and math.sqrt(rel.Y * rel.Y + rel.Z * rel.Z) <= half.Y
	end
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z
end

-- The kind of warm zone at a position ("Town", "Camp" or "Heater"), or nil if
-- it's cold there. Town and camp win over a heater.
function WarmthService.zoneKindAt(position: Vector3): string?
	local found: string? = nil
	for _, zone in CollectionService:GetTagged("WarmZone") do
		if zone:IsA("Part") and inZone(zone, position) then
			local kind = zone:GetAttribute("Kind")
			if kind ~= "Heater" then
				return if type(kind) == "string" then kind else "Camp"
			end
			found = "Heater"
		end
	end
	return found
end

function WarmthService.isWarm(position: Vector3): boolean
	return WarmthService.zoneKindAt(position) ~= nil
end

local function livingRoot(player: Player): BasePart?
	local character = player.Character
	if character == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root
end

local function publish(player: Player, depth: number?)
	local warmth = warmthByPlayer[player] or MAX
	player:SetAttribute("Warmth", math.floor(warmth * 10 + 0.5) / 10)
	if depth ~= nil then
		player:SetAttribute("Depth", depth)
	end
end

function WarmthService.setWarmth(player: Player, value: number)
	warmthByPlayer[player] = math.clamp(value, 0, MAX)
	publish(player, nil)
end

function WarmthService.blackout(player: Player)
	local lost = EconomyService.applyBlackoutLoss(player)
	WarmthService.setWarmth(player, MAX)
	Remotes.get("BlackedOut"):FireClient(player, lost)
	task.delay(FADE_TO_BLACK_SECONDS, function()
		if player.Parent == Players then
			ClaimService.spawnAtCamp(player)
		end
	end)
end

local function tick(dt: number)
	for _, player in Players:GetPlayers() do
		local root = livingRoot(player)
		local current = warmthByPlayer[player]
		if root and current then
			local position = root.Position
			local claim, z = ClaimService.locate(position)
			local multiplier = 1.0
			if claim and z then
				multiplier = Config.Bands[WorldGen.bandIndexAt(z, Config)].drain
			end
			local drain = Warmth.drainWith(multiplier, UpgradeService.coatDrainFactor(player), Config)
			local zone = WarmthService.zoneKindAt(position)
			if zone == "Town" or zone == "Camp" then
				secondWindReady[player] = true -- a new trip
			end
			local warmth = Warmth.step(current, dt, zone ~= nil, drain, Config)
			if warmth <= 0 and UpgradeService.forkOf(player, "Coat") == "SecondWind" then
				local used
				warmth, used = Warmth.secondWind(warmth, secondWindReady[player] ~= false, Config)
				if used then
					secondWindReady[player] = false
					Remotes.get("Notify"):FireClient(player, LoopText.secondWind(), "warn")
				end
			end
			warmthByPlayer[player] = warmth
			player:SetAttribute("WarmZone", zone or "")
			player:SetAttribute("WarmthDrain", if zone then 0 else math.floor(drain * 10 + 0.5) / 10)
			publish(player, if claim then z else 0)

			local warning = Warmth.isWarning(warmth, Config) and zone == nil
			if warning and not warned[player] then
				Remotes.get("Notify"):FireClient(player, LoopText.coldWarning(), "warn")
			end
			warned[player] = warning
			if warmth <= 0 then
				WarmthService.blackout(player)
			end
		end
	end
end

-- Decision (Review Focus 4): dying anywhere that isn't warm costs the same as
-- blacking out, so resetting your character can't dodge the loss.
local function onCharacterAdded(player: Player, character: Model)
	warmthByPlayer[player] = MAX
	publish(player, 0)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid == nil or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.Died:Connect(function()
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and not WarmthService.isWarm(root.Position) then
			local lost = EconomyService.applyBlackoutLoss(player)
			Remotes.get("BlackedOut"):FireClient(player, lost)
		end
	end)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

local function registerChecks()
	SelfCheck.add("town centre is warm", function()
		assert(WarmthService.isWarm(Vector3.new(0, 3, 0)), "town centre is cold")
	end)

	SelfCheck.add("camp is warm", function(player)
		local claim = ClaimService.getClaimOf(player)
		assert(claim, "player has no claim")
		local camp = ClaimGeometry.campSpawnCFrame(claim.origin, Config)
		assert(WarmthService.isWarm(camp.Position), "camp spawn is cold")
	end)

	SelfCheck.add("deep in the claim is cold", function(player)
		local claim = ClaimService.getClaimOf(player)
		assert(claim, "player has no claim")
		local cell = ClaimGeometry.cellCFrame(claim.origin, 11, 1, 10, Config)
		assert(not WarmthService.isWarm(cell.Position), "cell (11,1,10) is warm")
	end)
end

function WarmthService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		warmthByPlayer[player] = nil
		secondWindReady[player] = nil
		warned[player] = nil
	end)

	task.spawn(function()
		while true do
			local dt = task.wait(Config.Warmth.tickSeconds)
			local ok, err = pcall(tick, dt)
			if not ok then
				warn(`[WarmthService] tick failed: {err}`) -- keep ticking; one bad frame mustn't stop warmth
			end
		end
	end)

	registerChecks()
end

return WarmthService
