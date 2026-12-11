--!strict
-- Coins and the ore pack. The server owns both; the HUD reads them from
-- player attributes: Coins, PackCount, PackCapacity.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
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

function EconomyService.start()
	DataService.onLoaded(function(player)
		EconomyService.refreshAttributes(player)
	end)
end

return EconomyService
