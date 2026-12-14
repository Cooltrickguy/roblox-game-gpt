--!strict
-- Small effects for things the server says happened: a burst of ice chips
-- (in the block's colour) and a pop sound when a block breaks. When your own
-- swing breaks an ore block, a popup rises from it: "+1 Frostcopper", or, with
-- a full pack, "Pack full: Frostcopper lost".
--
-- Ore Sense (a Pack fork): the server sends the hidden ore near you, and each
-- one gets a glowing dot in its colour that shows through the ice.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local Mining = require(ReplicatedStorage.Shared.Logic.Mining)

local EffectsController = {}

local CHIP_COUNT = 12
local EFFECT_LIFETIME = 2
local POPUP_SECONDS = 1.2
local POPUP_RISE = 3 -- studs

local function burst(position: Vector3, color: Color3)
	local holder = Instance.new("Part")
	holder.Name = "BlockBurst"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.CFrame = CFrame.new(position)

	local chips = Instance.new("ParticleEmitter")
	chips.Rate = 0
	chips.Color = ColorSequence.new(color)
	chips.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 0),
	})
	chips.Lifetime = NumberRange.new(0.4, 0.8)
	chips.Speed = NumberRange.new(10, 20)
	chips.SpreadAngle = Vector2.new(180, 180)
	chips.Acceleration = Vector3.new(0, -40, 0)
	chips.Drag = 2
	chips.Parent = holder

	local sound: Sound? = nil
	if Theme.Sounds.pop ~= "" then
		sound = Instance.new("Sound")
		sound.SoundId = Theme.Sounds.pop
		sound.Parent = holder
	end

	holder.Parent = Workspace
	chips:Emit(CHIP_COUNT)
	if sound then
		sound:Play()
	end
	Debris:AddItem(holder, EFFECT_LIFETIME)
end

local function popup(position: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Attachment")
	anchor.Name = "OrePopup"
	anchor.WorldPosition = position
	anchor.Parent = Workspace.Terrain

	local gui = Instance.new("BillboardGui")
	gui.Adornee = anchor
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(240, 34)
	gui.StudsOffset = Vector3.new(0, 1, 0)
	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.Font = Theme.UI.font
	textLabel.TextScaled = true
	textLabel.Text = text
	textLabel.TextColor3 = color
	textLabel.TextStrokeColor3 = Theme.UI.textShadow
	textLabel.TextStrokeTransparency = 0.3
	textLabel.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local rise = TweenInfo.new(POPUP_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, rise, { StudsOffset = Vector3.new(0, 1 + POPUP_RISE, 0) }):Play()
	local fade = TweenInfo.new(POPUP_SECONDS * 0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, POPUP_SECONDS * 0.5)
	TweenService:Create(textLabel, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(gui, POPUP_SECONDS)
	Debris:AddItem(anchor, POPUP_SECONDS)
end

local senseMarkers: { Instance } = {}

local function showOreSense(list: any)
	for _, marker in senseMarkers do
		marker:Destroy()
	end
	table.clear(senseMarkers)
	if type(list) ~= "table" then
		return
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, entry in list do
		local look = Theme.Cells[entry.cellType]
		if typeof(entry.position) == "Vector3" and look then
			local anchor = Instance.new("Attachment")
			anchor.Name = "OreSense"
			anchor.WorldPosition = entry.position
			anchor.Parent = Workspace.Terrain
			local gui = Instance.new("BillboardGui")
			gui.Adornee = anchor
			gui.AlwaysOnTop = true
			gui.LightInfluence = 0
			gui.Size = UDim2.fromScale(2.4, 2.4) -- studs, so nearer ore looks bigger
			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromScale(1, 1)
			dot.BackgroundColor3 = look.color
			dot.BackgroundTransparency = Theme.World.oreSense
			dot.BorderSizePixel = 0
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = dot
			dot.Parent = gui
			gui.Parent = playerGui
			table.insert(senseMarkers, gui)
			table.insert(senseMarkers, anchor)
		end
	end
end

function EffectsController.start()
	Remotes.get("OreSense").OnClientEvent:Connect(showOreSense)
	local localPlayer = Players.LocalPlayer
	Remotes.get("BlockBroken").OnClientEvent:Connect(
		function(position: Vector3, cellType: number, collected: boolean, miner: Player?)
			local look = Theme.Cells[cellType]
			burst(position, if look then look.color else Color3.new(1, 1, 1))

			local oreId = Mining.oreOf(cellType, Config)
			if oreId and miner == localPlayer then
				local color = if collected and look then look.color else Theme.UI.alert
				popup(position, LoopText.orePickup(oreId, collected), color)
			end
		end
	)
end

return EffectsController
