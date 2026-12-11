--!strict
-- Turns mouse and touch input into mining hits.
--
-- PC: point at a block and hold the left mouse button.
-- Phone/tablet: touch a block and hold still for a moment. A touch that moves
-- more than a few pixels is a camera drag and never mines.
--
-- The client only picks a target and asks; the server checks every hit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MiningController = {}

local player = Players.LocalPlayer
local REACH = Config.Mining.reachBlocks * Config.Grid.blockSize
local RAY_LENGTH = 200

-- Current input state.
local mouseHeld = false
local touch: InputObject? = nil -- the touch that might become a mining touch
local touchStart = Vector2.zero
local touchStartedAt = 0
local touchIsDrag = false

local nextSwingAt = 0
local selection: SelectionBox
local raycastParams = RaycastParams.new()

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- The minable block under a screen ray, if it's in reach.
local function targetFromRay(ray: Ray): BasePart?
	local result = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, raycastParams)
	if result == nil then
		return nil
	end
	local part = result.Instance
	if not part:IsA("BasePart") or part:GetAttribute("Cell") == nil then
		return nil
	end
	local root = rootPart()
	if root == nil or (root.Position - part.Position).Magnitude > REACH then
		return nil
	end
	return part
end

local function isMiningTouch(): boolean
	return touch ~= nil and not touchIsDrag and os.clock() - touchStartedAt >= Config.Mining.touchHoldSeconds
end

-- Where the player is pointing right now, and whether they're asking to mine.
local function currentAim(): (BasePart?, boolean)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return nil, false
	end
	if touch ~= nil then
		if not isMiningTouch() then
			return nil, false
		end
		local pos = touch.Position
		return targetFromRay(camera:ScreenPointToRay(pos.X, pos.Y)), true
	end
	if UserInputService.MouseEnabled then
		local mouse = UserInputService:GetMouseLocation()
		return targetFromRay(camera:ViewportPointToRay(mouse.X, mouse.Y)), mouseHeld
	end
	return nil, false
end

local function onRenderStep()
	local target, wantsToMine = currentAim()
	selection.Adornee = target

	if target and wantsToMine and os.clock() >= nextSwingAt then
		nextSwingAt = os.clock() + Config.Mining.swingInterval
		Remotes.get("MineHit"):FireServer(target:GetAttribute("Slot"), target:GetAttribute("Cell"))
	end
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseHeld = true
	elseif input.UserInputType == Enum.UserInputType.Touch and touch == nil then
		touch = input
		touchStart = Vector2.new(input.Position.X, input.Position.Y)
		touchStartedAt = os.clock()
		touchIsDrag = false
	end
end

local function onInputChanged(input: InputObject)
	if input == touch and not touchIsDrag then
		local moved = (Vector2.new(input.Position.X, input.Position.Y) - touchStart).Magnitude
		-- Moving before the hold kicks in means a camera drag. Once mining, small
		-- finger wobbles are fine; the aim just follows the finger.
		if moved > Config.Mining.touchDragPixels and not isMiningTouch() then
			touchIsDrag = true
		end
	end
end

local function onInputEnded(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseHeld = false
	elseif input == touch then
		touch = nil
	end
end

function MiningController.start()
	raycastParams.FilterType = Enum.RaycastFilterType.Include
	raycastParams.FilterDescendantsInstances = { Workspace:WaitForChild("Claims") }

	selection = Instance.new("SelectionBox")
	selection.Name = "MiningTarget"
	selection.LineThickness = 0.08
	selection.Color3 = Color3.new(1, 1, 1)
	selection.SurfaceTransparency = 1
	selection.Parent = player:WaitForChild("PlayerGui")

	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputChanged:Connect(onInputChanged)
	UserInputService.InputEnded:Connect(onInputEnded)
	RunService.RenderStepped:Connect(onRenderStep)
end

return MiningController
