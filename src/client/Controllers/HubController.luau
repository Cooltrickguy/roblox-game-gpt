--!strict
-- The hub, from your side: what the prompts say, and the way back to camp.
--
-- ProximityPrompts are shared, but each player can change the text of their
-- own copy. So the Great Hearth's prompt says what selling gets you ("Sell 5
-- bars (120 coins)"), your Forge's says what using it will do ("Collect 3
-- bars, load 12 ore") and your Workbench's how many upgrades you can afford.
-- Other players' Forges and Workbenches keep their plain text.
--
-- While you're in town, a marker over your camp shows the way back, and how
-- many upgrades your coins would buy there. Out of town, a marker points to
-- your Supply Cabin once it matters (Logic/Explore.markerKind).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Explore = require(ReplicatedStorage.Shared.Logic.Explore)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local Upgrades = require(ReplicatedStorage.Shared.Logic.Upgrades)
local HudController = require(script.Parent.HudController)

local HubController = {}

local player = Players.LocalPlayer
local MARKER_CHECK_SECONDS = 0.25
local CABIN_MARKER_HIDE_STUDS = 16 -- close enough that the cabin's own sign and prompt take over

local function number(name: string, default: number): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function levelsNow(): { [string]: number }
	local levels: { [string]: number } = {}
	for _, track in Config.Upgrades.tracks do
		levels[track] = number(`Up_{track}`, 1)
	end
	return levels
end

local function cabinSearched(): boolean
	return player:GetAttribute("Cabin") == "searched"
end

local function affordable(): number
	return Upgrades.affordableCount(levelsNow(), number("Coins", 0), Config, cabinSearched())
end

local function isMine(prompt: ProximityPrompt): boolean
	local slot = player:GetAttribute("ClaimSlot")
	return slot ~= nil and prompt:GetAttribute("Slot") == slot
end

local function updateSell(prompt: ProximityPrompt)
	prompt.ActionText = LoopText.hearthPrompt(number("BarCount", 0), number("BarValue", 0))
end

local function updateForge(prompt: ProximityPrompt)
	if not isMine(prompt) then
		prompt.ActionText = "Use Forge"
		return
	end
	local _, capacity = Upgrades.forgeStats(number("Up_Forge", 1), Config)
	local packOre = number("PackCount", 0)
	local room = math.max(0, capacity - number("ForgeQueued", 0))
	prompt.ActionText = LoopText.forgePrompt(number("ForgeReady", 0), math.min(packOre, room), packOre)
end

local function updateWorkbench(prompt: ProximityPrompt)
	prompt.ActionText = if isMine(prompt) then LoopText.workbenchPrompt(affordable()) else "Upgrade"
end

local UPDATERS: { [string]: (ProximityPrompt) -> () } = {
	SellPrompt = updateSell,
	ForgePrompt = updateForge,
	WorkbenchPrompt = updateWorkbench,
}

local function refreshAll()
	for tag, update in UPDATERS do
		for _, prompt in CollectionService:GetTagged(tag) do
			if prompt:IsA("ProximityPrompt") then
				update(prompt)
			end
		end
	end
end

local function bindPrompts()
	-- Prompts stream in and out; label each as it arrives.
	for tag, update in UPDATERS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(prompt)
			if prompt:IsA("ProximityPrompt") then
				update(prompt)
			end
		end)
	end
	local watched = { "BarCount", "BarValue", "ClaimSlot", "PackCount", "ForgeQueued", "ForgeReady", "Coins", "Cabin" }
	for _, track in Config.Upgrades.tracks do
		table.insert(watched, `Up_{track}`)
	end
	for _, name in watched do
		player:GetAttributeChangedSignal(name):Connect(refreshAll)
	end
	refreshAll()
end

-- A position attribute on your own ClaimSlots.SlotN folder.
local function slotPosition(name: string): Vector3?
	local slot = player:GetAttribute("ClaimSlot")
	local slots = Workspace:FindFirstChild("ClaimSlots")
	if type(slot) ~= "number" or slots == nil then
		return nil
	end
	local folder = slots:FindFirstChild(`Slot{slot}`)
	local position = folder and folder:GetAttribute(name)
	return if typeof(position) == "Vector3" then position else nil
end

local function campPosition(): Vector3?
	return slotPosition("CampPosition")
end

local function bindCampMarker()
	local marker, text, anchor = HudController.makeMarker("Camp")
	marker.Size = UDim2.fromOffset(230, 36)
	task.spawn(function()
		while true do
			local campAt = campPosition()
			if campAt and player:GetAttribute("WarmZone") == "Town" then
				anchor.WorldPosition = campAt
				text.Text = LoopText.campMarker(affordable())
				marker.Enabled = true
			else
				marker.Enabled = false
			end
			task.wait(MARKER_CHECK_SECONDS)
		end
	end)
end

local function cabinMarkerText(): string?
	local state = player:GetAttribute("Cabin")
	if type(state) ~= "string" or player:GetAttribute("WarmZone") == "Town" then
		return nil
	end
	local pinned = player:GetAttribute("Goal")
	local _, _, needsCabin =
		Upgrades.nextGoal(levelsNow(), if type(pinned) == "string" then pinned else nil, Config, cabinSearched())
	local kind = Explore.markerKind(state, number("Deepest", 0), needsCabin, Config)
	if kind == "search" then
		return LoopText.cabinMarker()
	elseif kind == "find" then
		return LoopText.cabinFindMarker()
	end
	return nil
end

local function bindCabinMarker()
	local marker, text, anchor = HudController.makeMarker("Cabin")
	task.spawn(function()
		while true do
			local cabinAt = slotPosition("CabinPosition")
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local label = cabinMarkerText()
			local far = root == nil
				or not root:IsA("BasePart")
				or cabinAt == nil
				or (root.Position - cabinAt).Magnitude > CABIN_MARKER_HIDE_STUDS
			if cabinAt and label and far then
				anchor.WorldPosition = cabinAt
				text.Text = label
				marker.Enabled = true
			else
				marker.Enabled = false
			end
			task.wait(MARKER_CHECK_SECONDS)
		end
	end)
end

function HubController.start()
	bindPrompts()
	bindCampMarker()
	bindCabinMarker()
end

return HubController
