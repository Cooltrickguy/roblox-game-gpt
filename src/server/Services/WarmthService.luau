--!strict
-- Warmth: the dig timer. It drains in the cold (faster in deeper bands) and
-- refills inside any warm zone (the town, each camp). At zero you black out:
-- you lose half of each ore and wake at your camp.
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
local ClaimService = require(script.Parent.ClaimService)
local EconomyService = require(script.Parent.EconomyService)
local ClaimGeometry = require(script.Parent.Parent.World.ClaimGeometry)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

local WarmthService = {}

local MAX = Config.Warmth.max
local FADE_TO_BLACK_SECONDS = 0.4 -- matches the HUD's fade, so the move to camp is hidden

local warmthByPlayer: { [Player]: number } = {}

function WarmthService.isWarm(position: Vector3): boolean
	for _, zone in CollectionService:GetTagged("WarmZone") do
		if zone:IsA("Part") then
			local rel = zone.CFrame:PointToObjectSpace(position)
			local half = zone.Size / 2
			if zone.Shape == Enum.PartType.Cylinder then
				-- Roblox cylinders run along their X axis.
				if math.abs(rel.X) <= half.X and math.sqrt(rel.Y * rel.Y + rel.Z * rel.Z) <= half.Y then
					return true
				end
			elseif math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z then
				return true
			end
		end
	end
	return false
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
			local drain = Warmth.drainPerSecond(multiplier, 1, Config) -- coat upgrades arrive in build step 2
			local warmth = Warmth.step(current, dt, WarmthService.isWarm(position), drain, Config)
			warmthByPlayer[player] = warmth
			publish(player, if claim then z else 0)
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
