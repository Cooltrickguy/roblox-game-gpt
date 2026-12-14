--!strict
-- The Workbench at each camp: four upgrade tracks (Pick, Pack, Coat, Forge),
-- levels 1 to 5, and from level 3 a fork for Pick, Pack and Coat that can be
-- swapped for free. The rules and numbers are in Logic/Upgrades and
-- Config.Upgrades.
--
-- Using your own Workbench's prompt opens the Workbench screen (OpenWorkbench).
-- Buying (BuyUpgrade) and choosing a fork (ChooseFork) only work standing at
-- your own Workbench. Levels and forks are published as player attributes for
-- the client: Up_<track> and Fork_<track>.
--
-- Other services read the effects from here (pick damage, pack capacity, coat,
-- Forge speed) and can ask to hear about changes with onChanged.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local Mining = require(ReplicatedStorage.Shared.Logic.Mining)
local Upgrades = require(ReplicatedStorage.Shared.Logic.Upgrades)
local DataService = require(script.Parent.DataService)
local ClaimService = require(script.Parent.ClaimService)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

local UpgradeService = {}

local U = Config.Upgrades
local FORKS: { [string]: { string } } = U.forks :: any
local changedCallbacks: { (Player) -> () } = {}

local function notify(player: Player, text: string, kind: string)
	Remotes.get("Notify"):FireClient(player, text, kind)
end

function UpgradeService.levelOf(player: Player, track: string): number
	local data = DataService.getData(player)
	local level = data and data.upgrades[track]
	if type(level) ~= "number" then
		return 1
	end
	return math.clamp(level, 1, U.maxLevel)
end

-- The fork in effect for a track (nil below level 3 or when none is chosen).
function UpgradeService.forkOf(player: Player, track: string): string?
	local data = DataService.getData(player)
	local fork = data and data.forks[track]
	return Upgrades.activeFork(UpgradeService.levelOf(player, track), fork, Config)
end

-- Damage per swing at depth z, with Ice Breaker if chosen.
function UpgradeService.pickDamage(player: Player, z: number): number
	return Upgrades.pickDamage(
		UpgradeService.levelOf(player, "Pick"),
		UpgradeService.forkOf(player, "Pick"),
		Mining.bandHardness(z, Config),
		Config
	)
end

function UpgradeService.packCapacity(player: Player): number
	return Upgrades.packCapacity(UpgradeService.levelOf(player, "Pack"), UpgradeService.forkOf(player, "Pack"), Config)
end

function UpgradeService.coatDrainFactor(player: Player): number
	return Upgrades.coatDrainFactor(UpgradeService.levelOf(player, "Coat"), UpgradeService.forkOf(player, "Coat"), Config)
end

-- Seconds per ore, and how much ore the Forge holds.
function UpgradeService.forgeStats(player: Player): (number, number)
	return Upgrades.forgeStats(UpgradeService.levelOf(player, "Forge"), Config)
end

function UpgradeService.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

local function publish(player: Player)
	local data = DataService.getData(player)
	if data == nil then
		return
	end
	for _, track in U.tracks do
		player:SetAttribute(`Up_{track}`, UpgradeService.levelOf(player, track))
		if FORKS[track] then
			player:SetAttribute(`Fork_{track}`, data.forks[track] or "")
		end
	end
end

local function changed(player: Player)
	publish(player)
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

-- Whether the player is standing at their own camp's Workbench.
local function atOwnWorkbench(player: Player): boolean
	local claim = ClaimService.getClaimOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if claim == nil or root == nil or not root:IsA("BasePart") then
		return false
	end
	local folder = Workspace.ClaimSlots:FindFirstChild(`Slot{claim.slot}`)
	local position = folder and folder:GetAttribute("WorkbenchPosition")
	return typeof(position) == "Vector3" and (root.Position - position).Magnitude <= U.workbenchReach
end

function UpgradeService.buy(player: Player, track: any)
	local data = DataService.getData(player)
	if data == nil or type(track) ~= "string" or not table.find(U.tracks, track) then
		return
	end
	if not atOwnWorkbench(player) then
		notify(player, LoopText.upgradeRefused("far", 0), "warn")
		return
	end
	local level = UpgradeService.levelOf(player, track)
	local ok, reason = Upgrades.buyCheck(level, data.coins, Config)
	if not ok then
		notify(player, LoopText.upgradeRefused(reason or "", Upgrades.costToNext(level, Config) or 0), "warn")
		return
	end
	data.coins -= Upgrades.costToNext(level, Config) :: number
	data.upgrades[track] = level + 1
	changed(player)
	notify(player, LoopText.upgradeBought(track, level + 1, Upgrades.effectText(track, level + 1, Config)), "good")
end

function UpgradeService.chooseFork(player: Player, track: any, forkId: any)
	local data = DataService.getData(player)
	if data == nil or type(track) ~= "string" or type(forkId) ~= "string" then
		return
	end
	if not Upgrades.isFork(track, forkId, Config) or UpgradeService.levelOf(player, track) < U.forkLevel then
		return
	end
	if not atOwnWorkbench(player) then
		notify(player, LoopText.upgradeRefused("far", 0), "warn")
		return
	end
	if data.forks[track] == forkId then
		return
	end
	data.forks[track] = forkId
	changed(player)
	notify(player, LoopText.forkChosen(forkId), "good")
end

-- Studio only (DEV panel): every track one level up, free.
function UpgradeService.devLevelUp(player: Player)
	local data = DataService.getData(player)
	if data then
		for _, track in U.tracks do
			data.upgrades[track] = math.min(U.maxLevel, UpgradeService.levelOf(player, track) + 1)
		end
		changed(player)
	end
end

local function hookPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	prompt.Triggered:Connect(function(player)
		local claim = ClaimService.getClaimOf(player)
		if claim and claim.slot == prompt:GetAttribute("Slot") then
			Remotes.get("OpenWorkbench"):FireClient(player)
		else
			notify(player, LoopText.upgradeRefused("far", 0), "info")
		end
	end)
end

local function registerChecks()
	SelfCheck.add("upgrade levels are published", function(player)
		for _, track in U.tracks do
			assert(player:GetAttribute(`Up_{track}`) == UpgradeService.levelOf(player, track), `Up_{track} is wrong`)
		end
	end)

	SelfCheck.add("your Workbench is in reach from its prompt", function(player)
		local claim = ClaimService.getClaimOf(player)
		assert(claim, "player has no claim")
		local folder = Workspace.ClaimSlots[`Slot{claim.slot}`]
		local bench = folder:GetAttribute("WorkbenchPosition")
		assert(typeof(bench) == "Vector3", "no WorkbenchPosition attribute")
		-- The prompt reaches 12 studs from the table top; buying must work anywhere it does.
		assert(U.workbenchReach >= 12, "workbenchReach is shorter than the prompt's reach")
	end)
end

function UpgradeService.start()
	DataService.onLoaded(function(player)
		publish(player)
	end)
	Remotes.get("BuyUpgrade").OnServerEvent:Connect(UpgradeService.buy)
	Remotes.get("ChooseFork").OnServerEvent:Connect(UpgradeService.chooseFork)

	for _, prompt in CollectionService:GetTagged("WorkbenchPrompt") do
		hookPrompt(prompt)
	end
	CollectionService:GetInstanceAddedSignal("WorkbenchPrompt"):Connect(hookPrompt)
	registerChecks()
end

return UpgradeService
