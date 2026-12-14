--!strict
-- Each camp has a Forge. Raw ore must be smelted there into bars before the
-- Great Hearth will buy it: 1 ore → 1 bar, worth the ore's price.
--
-- Using your Forge (its prompt) first collects any finished bars, then loads
-- ore from your pack, rarest first, up to the Forge's capacity. Smelting takes
-- a few seconds per ore and runs while you're in the server, even when you're
-- away from camp. Speed and capacity grow with the Forge track at the Workbench
-- (Config.Forge, by level). The Forge's contents are saved with your data.
--
-- Published as player attributes for the HUD: ForgeQueued, ForgeReady,
-- ForgeSecondsLeft. Each Forge's sign shows its owner and what it's doing.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Forge = require(ReplicatedStorage.Shared.Logic.Forge)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local Pack = require(ReplicatedStorage.Shared.Logic.Pack)
local DataService = require(script.Parent.DataService)
local ClaimService = require(script.Parent.ClaimService)
local EconomyService = require(script.Parent.EconomyService)
local UpgradeService = require(script.Parent.UpgradeService)
local WarmthService = require(script.Parent.WarmthService)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

local ForgeService = {}

local SETTINGS = Config.Forge
local ORDER = Config.OreRarityOrder -- rarest first: the most valuable ore smelts first

-- The slot whose sign shows each player's Forge. Kept here (not read from
-- ClaimService) because the claim is already gone when release runs.
local slotOf: { [Player]: number } = {}

local function signOf(slot: number): BillboardGui?
	local slots = Workspace:FindFirstChild("ClaimSlots")
	local folder = slots and slots:FindFirstChild(`Slot{slot}`)
	local model = folder and folder:FindFirstChild("Forge")
	local body = model and model:FindFirstChild("Body")
	local sign = body and body:FindFirstChild("Sign")
	return if sign and sign:IsA("BillboardGui") then sign else nil
end

local function setSign(slot: number, title: string, status: string)
	local sign = signOf(slot)
	if sign == nil then
		return
	end
	local titleLabel = sign:FindFirstChild("Title")
	local statusLabel = sign:FindFirstChild("Status")
	if titleLabel and titleLabel:IsA("TextLabel") then
		titleLabel.Text = title
	end
	if statusLabel and statusLabel:IsA("TextLabel") then
		statusLabel.Text = status
	end
end

-- Pushes the Forge's state to the player's attributes and their camp's sign.
local function publish(player: Player)
	local data = DataService.getData(player)
	if data == nil then
		return
	end
	local secondsPerOre = UpgradeService.forgeStats(player)
	local queued = Forge.queued(data.forge)
	local ready = Forge.readyCount(data.forge)
	local secondsLeft = Forge.secondsLeft(data.forge, secondsPerOre)
	player:SetAttribute("ForgeQueued", queued)
	player:SetAttribute("ForgeReady", ready)
	player:SetAttribute("ForgeSecondsLeft", math.ceil(secondsLeft))

	local slot = slotOf[player]
	if slot then
		setSign(slot, `{player.DisplayName}'s Forge`, LoopText.forgeSign(queued, ready, secondsLeft))
	end
end

-- Collect finished bars, then load ore. Only the camp's owner can use it.
function ForgeService.use(player: Player, slot: number)
	local data = DataService.getData(player)
	if data == nil then
		return
	end
	local claim = ClaimService.getClaimOf(player)
	if claim == nil or claim.slot ~= slot then
		local other = ClaimService.getClaimBySlot(slot)
		EconomyService.notify(player, LoopText.forgeNotYours(other and other.owner.DisplayName), "info")
		return
	end

	local secondsPerOre, capacity = UpgradeService.forgeStats(player)
	local _, collected = Forge.collect(data.forge, data.bars)
	local _, loaded = Forge.load(data.forge, data.pack, capacity, ORDER)
	EconomyService.refreshAttributes(player)
	publish(player)

	local text, kind = LoopText.forgeUse({
		collected = collected,
		loaded = loaded,
		leftInPack = Pack.count(data.pack),
		queued = Forge.queued(data.forge),
		secondsLeft = Forge.secondsLeft(data.forge, secondsPerOre),
	})
	EconomyService.notify(player, text, kind)
end

-- Studio only (DEV panel): finish everything queued right now.
function ForgeService.smeltNow(player: Player)
	local data = DataService.getData(player)
	if data then
		Forge.step(data.forge, math.huge, (UpgradeService.forgeStats(player)), ORDER)
		publish(player)
	end
end

local function tick(dt: number)
	for player in slotOf do
		local data = DataService.getData(player)
		if data and Forge.queued(data.forge) > 0 then
			Forge.step(data.forge, dt, (UpgradeService.forgeStats(player)), ORDER)
			publish(player)
		end
	end
end

local function hookPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	prompt.Triggered:Connect(function(player)
		local slot = prompt:GetAttribute("Slot")
		if type(slot) == "number" then
			ForgeService.use(player, slot)
		end
	end)
end

local function onLoaded(player: Player)
	local claim = ClaimService.getClaimOf(player)
	if claim then
		slotOf[player] = claim.slot
	end
	publish(player)
end

local function onBeforeRelease(player: Player)
	local slot = slotOf[player]
	slotOf[player] = nil
	if slot then
		setSign(slot, "Forge", "Free camp")
	end
end

local function registerChecks()
	SelfCheck.add("your Forge is set up and warm", function(player)
		local slot = player:GetAttribute("ClaimSlot")
		assert(type(slot) == "number", "no ClaimSlot attribute")
		assert(slotOf[player] == slot, "ForgeService doesn't know this player's camp")
		local sign = signOf(slot)
		assert(sign, `Slot{slot} has no Forge sign`)
		local forgeAt = Workspace.ClaimSlots[`Slot{slot}`]:GetAttribute("ForgePosition")
		assert(typeof(forgeAt) == "Vector3", "no ForgePosition attribute")
		assert(WarmthService.isWarm(forgeAt), "the Forge stands in the cold")
	end)

	SelfCheck.add("Forge round trip: load, smelt, collect", function()
		local forge = {
			queue = { Frostcopper = 0, Glimmerite = 0, Emberstone = 0 },
			ready = { Frostcopper = 0, Glimmerite = 0, Emberstone = 0 },
			progress = 0,
		}
		local pack = { Frostcopper = 2, Glimmerite = 0, Emberstone = 1 }
		local seconds, capacity = Config.Forge.secondsPerOreByLevel[1], Config.Forge.capacityByLevel[1]
		local _, loaded = Forge.load(forge, pack, capacity, ORDER)
		assert(loaded == 3, `loaded {loaded}`)
		Forge.step(forge, 3 * seconds, seconds, ORDER)
		local bars = {}
		local _, collected = Forge.collect(forge, bars)
		assert(collected == 3 and bars.Emberstone == 1, "bars came out wrong")
	end)
end

function ForgeService.start()
	DataService.onLoaded(onLoaded)
	DataService.onBeforeRelease(onBeforeRelease)
	UpgradeService.onChanged(publish) -- a faster Forge changes the time left

	for _, prompt in CollectionService:GetTagged("ForgePrompt") do
		hookPrompt(prompt)
	end
	CollectionService:GetInstanceAddedSignal("ForgePrompt"):Connect(hookPrompt)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(SETTINGS.tickSeconds)
			local now = os.clock()
			local ok, err = pcall(tick, now - last)
			last = now
			if not ok then
				warn(`[ForgeService] tick failed: {err}`)
			end
		end
	end)

	registerChecks()
end

return ForgeService
