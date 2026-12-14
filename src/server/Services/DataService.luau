--!strict
-- Loads and saves each player's data with ProfileStore.
--
-- One save per player, locked to one server at a time. ProfileStore autosaves
-- every few minutes, saves when the player leaves, and saves on server shutdown.
--
-- Other services hook in with callbacks (all receive player, data):
--   onLoaded        after a player's data loads (also runs at once for players already loaded)
--   onBeforeSave    right before every save: autosave, leave and shutdown
--   onBeforeRelease when the player leaves, before their final save starts
-- Callbacks must not yield. They write into `data`; ProfileStore saves it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)
local Config = require(ReplicatedStorage.Shared.Config)

export type PlayerData = {
	coins: number,
	pack: { [string]: number }, -- raw ore carried (limited by pack capacity)
	bars: { [string]: number }, -- smelted bars carried, ready to sell at the Great Hearth
	forge: { queue: { [string]: number }, ready: { [string]: number }, progress: number }, -- Logic/Forge
	seed: number, -- 0 = this player's glacier hasn't been generated yet
	minedBits: string, -- MinedCodec text for the player's claim
	upgrades: { [string]: number }, -- Workbench track → level (1..5)
	forks: { [string]: string }, -- track → chosen fork id ("" = none yet)
	heaters: { number }, -- cells (grid indices) with a placed heater
	heaterStock: number, -- heaters picked up and carried, ready to place again
	freeHeaterUsed: boolean, -- the first heater is free
	goal: string, -- the Workbench track the player pinned as their goal ("" = suggest one)
	deepest: number, -- the deepest z the player has mined a block at
	cabin: string, -- the Supply Cabin: "frozen", "thawed" or "searched" (Logic/Explore)
	bandsRewarded: number, -- the deepest band (index into Config.Bands) already rewarded
	dataVersion: number,
}

type Callback = (Player, PlayerData) -> ()

local DataService = {}

DataService.TEMPLATE = {
	coins = 0,
	pack = { Frostcopper = 0, Glimmerite = 0, Emberstone = 0 },
	-- Added with the Forge. Older saves get these from Reconcile, empty.
	bars = { Frostcopper = 0, Glimmerite = 0, Emberstone = 0 },
	forge = {
		queue = { Frostcopper = 0, Glimmerite = 0, Emberstone = 0 },
		ready = { Frostcopper = 0, Glimmerite = 0, Emberstone = 0 },
		progress = 0,
	},
	seed = 0,
	minedBits = "",
	-- Added with the Workbench and heaters. Older saves get these from Reconcile.
	upgrades = { Pick = 1, Pack = 1, Coat = 1, Forge = 1 },
	forks = { Pick = "", Pack = "", Coat = "" },
	heaters = {},
	heaterStock = 0,
	freeHeaterUsed = false,
	-- Added with the progression pass. Older saves get these from Reconcile.
	goal = "",
	deepest = 0,
	-- Added with the exploration pass. Older saves get these from Reconcile.
	cabin = "frozen",
	bandsRewarded = 1,
	dataVersion = 1,
}

local KICK_SESSION_TAKEN = "Your save was opened in another server. Please rejoin."
local KICK_LOAD_FAILED = "Couldn't load your save. Please rejoin."

local store: any = nil
local profiles: { [Player]: any } = {}
local left: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local changed = Instance.new("BindableEvent") -- fires when any player loads or leaves

local loadedCallbacks: { Callback } = {}
local beforeSaveCallbacks: { Callback } = {}
local beforeReleaseCallbacks: { Callback } = {}

local function runCallbacks(list: { Callback }, player: Player, data: PlayerData)
	for _, callback in list do
		local ok, err = pcall(callback, player, data)
		if not ok then
			warn(`[DataService] A callback failed for {player.Name}: {err}`)
		end
	end
end

local function isInGame(player: Player): boolean
	return not left[player] and player.Parent == Players
end

local function loadPlayer(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return not isInGame(player)
		end,
	})

	if profile == nil then
		if isInGame(player) then
			player:Kick(KICK_LOAD_FAILED)
		end
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()

	-- The session can end without us asking: another server took it, or the
	-- server is shutting down. Only the first deserves a kick and a message.
	profile.OnSessionEnd:Connect(function()
		if profiles[player] ~= profile then
			return -- we released it ourselves when the player left
		end
		profiles[player] = nil
		if ProfileStore.IsClosing then
			return
		end
		if isInGame(player) then
			player:Kick(KICK_SESSION_TAKEN)
		end
	end)

	if not isInGame(player) then
		profile:EndSession() -- they left while the save was loading
		return
	end

	profiles[player] = profile
	profile.OnSave:Connect(function()
		runCallbacks(beforeSaveCallbacks, player, profile.Data)
	end)

	print(`[DataService] Loaded data for {player.Name}`)
	runCallbacks(loadedCallbacks, player, profile.Data)
	changed:Fire()
end

local function releasePlayer(player: Player)
	left[player] = true
	local profile = profiles[player]
	if profile ~= nil then
		runCallbacks(beforeReleaseCallbacks, player, profile.Data)
		profiles[player] = nil -- before EndSession, so OnSessionEnd knows we asked for it
		profile:EndSession()
	end
	changed:Fire()
end

function DataService.start()
	store = ProfileStore.New(Config.Data.storeName, DataService.TEMPLATE)

	Players.PlayerAdded:Connect(loadPlayer)
	Players.PlayerRemoving:Connect(releasePlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end
end

-- The player's data, or nil if it hasn't loaded (or they've left).
function DataService.getData(player: Player): PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

-- Yields until the player's data loads. Returns nil if they leave first.
function DataService.waitForData(player: Player): PlayerData?
	while true do
		local profile = profiles[player]
		if profile then
			return profile.Data
		end
		if not isInGame(player) then
			return nil
		end
		changed.Event:Wait()
	end
end

function DataService.onLoaded(callback: Callback)
	table.insert(loadedCallbacks, callback)
	for player, profile in profiles do
		runCallbacks({ callback }, player, profile.Data)
	end
end

function DataService.onBeforeSave(callback: Callback)
	table.insert(beforeSaveCallbacks, callback)
end

function DataService.onBeforeRelease(callback: Callback)
	table.insert(beforeReleaseCallbacks, callback)
end

return DataService
