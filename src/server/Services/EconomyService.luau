--!strict
-- Coins and the ore pack. The server owns both; the HUD reads them from
-- player attributes: Coins, PackCount, PackCapacity.
-- Selling happens at the Great Hearth's prompt (tagged SellPrompt).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Pack = require(ReplicatedStorage.Shared.Logic.Pack)
local DataService = require(script.Parent.DataService)

local EconomyService = {}

local function capacityOf(_player: Player): number
	return Config.Pack.baseCapacity -- Pack upgrades arrive in build step 2
end

function EconomyService.refreshAttributes(player: Player)
	local data = DataService.getData(player)
	if data == nil then
		return
	end
	player:SetAttribute("Coins", data.coins)
	player:SetAttribute("PackCount", Pack.count(data.pack))
	player:SetAttribute("PackCapacity", capacityOf(player))
end

-- Adds ore to the player's pack, up to capacity. Returns how many fit.
function EconomyService.addOre(player: Player, oreId: string, count: number): number
	local data = DataService.getData(player)
	if data == nil then
		return 0
	end
	local added = Pack.add(data.pack, oreId, count, capacityOf(player))
	if added > 0 then
		EconomyService.refreshAttributes(player)
	end
	return added
end

-- Sells the whole pack. Always tells the player what happened, even when the
-- pack was empty, so the HUD can say "Nothing to sell yet".
function EconomyService.sellAll(player: Player): Pack.SellSummary
	local data = DataService.getData(player)
	if data == nil then
		return { total = 0, lines = {} }
	end
	local summary = Pack.sellSummary(data.pack, Config)
	data.coins += summary.total
	Pack.clear(data.pack)
	EconomyService.refreshAttributes(player)
	Remotes.get("SoldOre"):FireClient(player, summary)
	return summary
end

function EconomyService.addCoins(player: Player, amount: number)
	local data = DataService.getData(player)
	if data then
		data.coins += amount
		EconomyService.refreshAttributes(player)
	end
end

function EconomyService.clearPack(player: Player)
	local data = DataService.getData(player)
	if data then
		Pack.clear(data.pack)
		EconomyService.refreshAttributes(player)
	end
end

-- Blacking out (or dying in the cold) loses part of each ore. Returns what was lost.
function EconomyService.applyBlackoutLoss(player: Player): { [string]: number }
	local data = DataService.getData(player)
	if data == nil then
		return {}
	end
	local lost = Pack.blackoutLoss(data.pack, Config.Warmth.blackoutLoseFraction)
	EconomyService.refreshAttributes(player)
	return lost
end

local function hookSellPrompt(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(player)
			EconomyService.sellAll(player)
		end)
	end
end

function EconomyService.start()
	DataService.onLoaded(function(player)
		EconomyService.refreshAttributes(player)
	end)

	for _, prompt in CollectionService:GetTagged("SellPrompt") do
		hookSellPrompt(prompt)
	end
	CollectionService:GetInstanceAddedSignal("SellPrompt"):Connect(hookSellPrompt)
end

return EconomyService
