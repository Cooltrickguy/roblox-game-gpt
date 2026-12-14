--!strict
-- Turns mouse, touch and gamepad input into mining hits.
--
-- PC: point at a block and hold the left mouse button.
-- Phone/tablet: touch a block and hold still for a moment. A touch that moves
-- more than a few pixels is a camera drag and never mines.
-- Gamepad: aim with the camera (a dot marks the centre of the screen) and hold
-- the right trigger (R2).
--
-- The client only picks a target and asks; the server checks every hit.
-- Before asking, it sorts the target (Mining.aimState) so the player sees why
-- a swing won't work: the outline turns red for a block out of reach or in
-- someone else's claim (no swing is sent), and amber for ore that a full pack
-- can't hold (the swing still breaks it). While holding, a hint explains.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local Mining = require(ReplicatedStorage.Shared.Logic.Mining)
local HudController = require(script.Parent.HudController)

local MiningController = {}

local player = Players.LocalPlayer
local REACH = Config.Mining.reachBlocks * Config.Grid.blockSize
local RAY_LENGTH = 200
local OUTLINE_RANGE = REACH * 2.5 -- blocks further than this get no outline or hint
local OUTLINE_COLOR = {
	ok = Color3.new(1, 1, 1),
	fullOre = Theme.UI.warn,
	tooFar = Theme.UI.alert,
	notYours = Theme.UI.alert,
	cabin = Theme.UI.alert,
}

-- Current input state.
local mouseHeld = false
local triggerHeld = false -- gamepad R2
local touch: InputObject? = nil -- the touch that might become a mining touch
local touchStart = Vector2.zero
local touchStartedAt = 0
local touchIsDrag = false

local nextSwingAt = 0
local selection: SelectionBox
local crosshair: Frame
local raycastParams = RaycastParams.new()

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- The block under a screen ray, if it's near enough to be worth outlining.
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
	if root == nil or (root.Position - part.Position).Magnitude > OUTLINE_RANGE then
		return nil
	end
	return part
end

local function ownerNameOf(slot: number): string?
	local claims = Workspace:FindFirstChild("Claims")
	local folder = claims and claims:FindFirstChild(`Slot{slot}`)
	local name = folder and folder:GetAttribute("OwnerName")
	return if type(name) == "string" then name else nil
end

-- "ok", "tooFar", "notYours", "cabin" or "fullOre" (see Mining.aimState).
local function aimStateOf(target: BasePart): string
	local root = rootPart()
	local count = player:GetAttribute("PackCount") or 0
	local capacity = player:GetAttribute("PackCapacity") or Config.Pack.baseCapacity
	local mySlot = player:GetAttribute("ClaimSlot")
	return Mining.aimState({
		distance = if root then (root.Position - target.Position).Magnitude else math.huge,
		reach = REACH,
		targetSlot = target:GetAttribute("Slot") or 0,
		mySlot = if type(mySlot) == "number" then mySlot else nil,
		isOre = Mining.oreOf(target:GetAttribute("CellType") or 0, Config) ~= nil,
		packFull = capacity > 0 and count >= capacity,
		unbreakable = target:GetAttribute("CellType") == Config.Cells.Cabin,
	})
end

local function isMiningTouch(): boolean
	return touch ~= nil and not touchIsDrag and os.clock() - touchStartedAt >= Config.Mining.touchHoldSeconds
end

local function usingGamepad(): boolean
	return string.find(UserInputService:GetLastInputType().Name, "Gamepad") ~= nil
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
	if usingGamepad() then
		local centre = camera.ViewportSize / 2
		return targetFromRay(camera:ViewportPointToRay(centre.X, centre.Y)), triggerHeld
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
	if target == nil then
		HudController.setHint(nil)
		return
	end

	local state = aimStateOf(target)
	selection.Color3 = OUTLINE_COLOR[state] or OUTLINE_COLOR.ok
	if wantsToMine and state ~= "ok" then
		HudController.setHint(LoopText.miningHint(state, ownerNameOf(target:GetAttribute("Slot") or 0)))
	else
		HudController.setHint(nil)
	end

	local canSwing = state == "ok" or state == "fullOre"
	if canSwing and wantsToMine and os.clock() >= nextSwingAt then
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
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		triggerHeld = true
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
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		triggerHeld = false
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

	-- Gamepad only: a small dot at the centre of the screen, where you aim.
	local dotGui = Instance.new("ScreenGui")
	dotGui.Name = "Crosshair"
	dotGui.IgnoreGuiInset = true
	dotGui.ResetOnSpawn = false
	crosshair = Instance.new("Frame")
	crosshair.Name = "Dot"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(6, 6)
	crosshair.BackgroundColor3 = Color3.new(1, 1, 1)
	crosshair.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = crosshair
	local ring = Instance.new("UIStroke")
	ring.Color = Theme.UI.textShadow
	ring.Thickness = 1
	ring.Parent = crosshair
	crosshair.Parent = dotGui
	dotGui.Parent = player:WaitForChild("PlayerGui")
	local function showDot()
		crosshair.Visible = usingGamepad()
		if not crosshair.Visible then
			triggerHeld = false
		end
	end
	UserInputService.LastInputTypeChanged:Connect(showDot)
	showDot()

	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputChanged:Connect(onInputChanged)
	UserInputService.InputEnded:Connect(onInputEnded)
	RunService.RenderStepped:Connect(onRenderStep)
end

return MiningController
