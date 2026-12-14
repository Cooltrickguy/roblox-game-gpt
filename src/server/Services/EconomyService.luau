--!strict
-- Coins, the ore pack, and the bars a player carries. The server owns all of
-- them; the HUD reads them from player attributes:
--   Ore_<id>, Bar_<id>   per-ore counts (set first, so they are fresh when a
--                        count below changes)
--   BarCount, BarValue   bars carried, and what they sell for
--   Coins, PackCount, PackCapacity
--
-- Ore is smelted into bars at the camp Forge (ForgeService). Bars sell at the
-- Great Hearth's prompt (tagged SellPrompt), one coin price per bar, the same
-- price the ore had.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local Pack = require(ReplicatedStorage.Shared.Logic.Pack)
local DataService = require(script.Parent.DataService)
local UpgradeService = require(script.Parent.UpgradeService)

local EconomyService = {}

local function capacityOf(player: Player): number
	return UpgradeService.packCapacity(player)
end

-- Sends a short message to the player's HUD (see LoopText for the kinds).
function EconomyService.notify(player: Player, text: string, kind: string)
	Remotes.get("Notify"):FireClient(player, text, kind)
end

function EconomyService.refreshAttributes(player: Player)
	local data = DataService.getData(player)
	if data == nil then
		return
	end
	for _, oreId in Config.OreOrder do
		player:SetAttribute(`Ore_{oreId}`, data.pack[oreId] or 0)
		player:SetAttribute(`Bar_{oreId}`, data.bars[oreId] or 0)
	end
	player:SetAttribute("BarValue", Pack.sellSummary(data.bars, Config).total)
	player:SetAttribute("BarCount", Pack.count(data.bars))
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

-- Sells every bar the player carries. With nothing to sell, a Notify says why
-- (raw ore has to go through the Forge first) instead of a sale.
function EconomyService.sellAll(player: Player): Pack.SellSummary
	local data = DataService.getData(player)
	if data == nil then
		return { total = 0, lines = {} }
	end
	local summary = Pack.sellSummary(data.bars, Config)
	if summary.total <= 0 then
		local text, kind = LoopText.sellHint(Pack.count(data.bars), Pack.count(data.pack))
		if text then
			EconomyService.notify(player, text, kind)
		end
		return summary
	end
	data.coins += summary.total
	Pack.clear(data.bars)
	EconomyService.refreshAttributes(player)
	-- The tally ends with how close the goal is now.
	local track, cost, nextLevel, needsCabin = UpgradeService.goalOf(player)
	local message = table.clone(summary) :: any
	message.goal = if needsCabin
		then LoopText.cabinGoal(Config.Cabin.minCell[3], data.cabin)
		else LoopText.goalAfterSale(track, nextLevel, data.coins, cost)
	Remotes.get("SoldOre"):FireClient(player, message)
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

-- Blacking out (or dying in the cold) loses part of each ore in the pack.
-- Bars and the Forge are safe. Returns what was lost.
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
	-- Buying spends coins, and Pack upgrades change the capacity.
	UpgradeService.onChanged(EconomyService.refreshAttributes)

	for _, prompt in CollectionService:GetTagged("SellPrompt") do
		hookSellPrompt(prompt)
	end
	CollectionService:GetInstanceAddedSignal("SellPrompt"):Connect(hookSellPrompt)
end

return EconomyService
