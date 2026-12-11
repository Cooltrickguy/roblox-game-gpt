--!strict
-- Small effects for things the server says happened: a burst of ice chips
-- (in the block's colour) and a pop sound when a block breaks.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local EffectsController = {}

local CHIP_COUNT = 12
local EFFECT_LIFETIME = 2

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

function EffectsController.start()
	Remotes.get("BlockBroken").OnClientEvent:Connect(function(position: Vector3, cellType: number)
		local look = Theme.Cells[cellType]
		burst(position, if look then look.color else Color3.new(1, 1, 1))
	end)
end

return EffectsController
