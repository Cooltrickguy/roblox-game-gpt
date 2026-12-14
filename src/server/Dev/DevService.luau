--!strict
-- Studio-only test actions, triggered by the DEV panel's buttons.
-- In a live server this does nothing, so the buttons can't be abused there.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local EconomyService = require(script.Parent.Parent.Services.EconomyService)
local ExploreService = require(script.Parent.Parent.Services.ExploreService)
local ForgeService = require(script.Parent.Parent.Services.ForgeService)
local HeaterService = require(script.Parent.Parent.Services.HeaterService)
local UpgradeService = require(script.Parent.Parent.Services.UpgradeService)
local WarmthService = require(script.Parent.Parent.Services.WarmthService)

local DevService = {}

local DEV_COINS = 500

-- Action name → what it does. Later tasks add more with DevService.addAction.
local actions: { [string]: (Player) -> () } = {
	FillPack = function(player)
		local capacity = player:GetAttribute("PackCapacity") or 0
		EconomyService.addOre(player, "Frostcopper", capacity)
	end,
	EmptyPack = function(player)
		EconomyService.clearPack(player)
	end,
	AddCoins = function(player)
		EconomyService.addCoins(player, DEV_COINS)
	end,
	Warmth10 = function(player)
		WarmthService.setWarmth(player, 10)
	end,
	SmeltNow = function(player)
		ForgeService.smeltNow(player)
	end,
	HeaterCost = function(player)
		HeaterService.devGrant(player)
	end,
	LevelUp = function(player)
		UpgradeService.devLevelUp(player)
	end,
	ThawCabin = function(player)
		ExploreService.devThaw(player)
	end,
	ResetExplore = function(player)
		ExploreService.devReset(player)
	end,
}

function DevService.addAction(name: string, fn: (Player) -> ())
	actions[name] = fn
end

function DevService.start()
	if not RunService:IsStudio() then
		return
	end
	Remotes.get("DevAction").OnServerEvent:Connect(function(player: Player, action: any)
		local fn = type(action) == "string" and actions[action]
		if fn then
			fn(player)
		end
	end)
end

return DevService
