--!strict
-- The on-screen HUD. Everything it shows comes from the server, through
-- player attributes (Coins, PackCount, PackCapacity, Ore_<id>, BarCount,
-- BarValue, ForgeQueued, ForgeReady, ForgeSecondsLeft, Warmth, WarmZone,
-- WarmthDrain, HeaterSpot, Depth, Up_<track>, Goal) and the SoldOre, Notify and
-- BlackedOut remotes.
--
--   top left      warmth bar with a line saying where you're warm or how long
--                 the cold allows, pack meter (turns amber near full, red when
--                 full), and how much of each ore is in the pack
--   top right     coins (counts up when they change), bars carried, the Forge, depth;
--                 under it, the upgrade you're saving for with a progress bar
--   top centre    short messages from the server (Notify), newest last
--   bottom centre a mining hint while a swing can't work; "Pack full" banner
--   right side   the heater button: places a heater where you stand (shows
--                the cost, or that it's free / carried; dimmed, with the
--                reason, where a heater can't go). Also H on a keyboard and
--                Y on a gamepad; a corner tag shows the key.
--   middle        sell tally for a few seconds after selling
--   in the world  markers over your Forge (pack full or bars ready) and the
--                 Great Hearth (bars to sell)
--   full screen   frost creeping in as warmth runs low; the blackout fade

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local Upgrades = require(ReplicatedStorage.Shared.Logic.Upgrades)
local Warmth = require(ReplicatedStorage.Shared.Logic.Warmth)

local HudController = {}

local player = Players.LocalPlayer
local UI = Theme.UI

local MIN_TEXT = 14
local MAX_TEXT = 28
local TALLY_SECONDS = 3
local COIN_COUNT_SECONDS = 0.5
local FROST_MAX_OPACITY_TRANSPARENCY = 0.55 -- frost at warmth 0
local BLACKOUT_FADE_IN = 0.4
local BLACKOUT_HOLD = 0.8
local BLACKOUT_FADE_OUT = 0.6
local BLACKOUT_MESSAGE = "You blacked out. Half your ore was lost; bars are safe."
local PACK_NEARLY_FULL = 0.8 -- the pack meter turns amber from here
local TOAST_SECONDS = 4
local TOAST_MAX = 3
local MARKER_HIDE_WITHIN = 24 -- studs: close enough to see the thing itself
local MARKER_CHECK_SECONDS = 0.25

-- Built in start(); other controllers (T12) reach these through HudController.
HudController.gui = nil :: ScreenGui?
HudController.warmthFill = nil :: Frame?

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function panel(name: string, props: { [string]: any }): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = UI.panel
	frame.BackgroundTransparency = UI.panelTransparency
	frame.BorderSizePixel = 0
	for key, value in props do
		(frame :: any)[key] = value
	end
	corner(frame, 8)
	return frame
end

local function label(name: string, text: string, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Text = text
	l.BackgroundTransparency = 1
	l.Font = UI.font
	l.TextColor3 = UI.text
	l.TextStrokeColor3 = UI.textShadow
	l.TextStrokeTransparency = 0.5
	l.TextScaled = true
	for key, value in props do
		(l :: any)[key] = value
	end
	local limits = Instance.new("UITextSizeConstraint")
	limits.MinTextSize = MIN_TEXT
	limits.MaxTextSize = MAX_TEXT
	limits.Parent = l
	return l
end

local function bar(name: string, color: Color3, props: { [string]: any }): (Frame, Frame)
	local back = Instance.new("Frame")
	back.Name = name
	back.BackgroundColor3 = UI.barBack
	back.BorderSizePixel = 0
	for key, value in props do
		(back :: any)[key] = value
	end
	corner(back, 6)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = back
	corner(fill, 6)
	return back, fill
end

local function buildGui(): { [string]: any }
	local gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 1

	-- Top left: warmth and pack.
	local left = panel("Status", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 12, 0, 12),
		Size = UDim2.fromScale(0.26, 0.18),
	})
	local leftLimits = Instance.new("UISizeConstraint")
	leftLimits.MinSize = Vector2.new(190, 96)
	leftLimits.MaxSize = Vector2.new(360, 168)
	leftLimits.Parent = left
	left.Parent = gui

	local warmthLabel = label("WarmthLabel", "Warmth", {
		Position = UDim2.fromScale(0.05, 0.04),
		Size = UDim2.fromScale(0.9, 0.19),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	warmthLabel.Parent = left
	local warmthBar, warmthFill = bar("WarmthBar", UI.warmth, {
		Position = UDim2.fromScale(0.05, 0.25),
		Size = UDim2.fromScale(0.9, 0.12),
	})
	warmthBar.Parent = left

	local packLabel = label("PackLabel", "Pack 0/0", {
		Position = UDim2.fromScale(0.05, 0.42),
		Size = UDim2.fromScale(0.9, 0.19),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	packLabel.Parent = left
	local packBar, packFill = bar("PackBar", UI.pack, {
		Position = UDim2.fromScale(0.05, 0.63),
		Size = UDim2.fromScale(0.9, 0.09),
	})
	packBar.Parent = left

	-- One swatch (the ore's block colour) and count per ore.
	local oreRow = Instance.new("Frame")
	oreRow.Name = "OreRow"
	oreRow.BackgroundTransparency = 1
	oreRow.Position = UDim2.fromScale(0.05, 0.77)
	oreRow.Size = UDim2.fromScale(0.9, 0.19)
	oreRow.Parent = left
	local oreCounts: { [string]: TextLabel } = {}
	for i, oreId in Config.OreOrder do
		local cell = Instance.new("Frame")
		cell.Name = oreId
		cell.BackgroundTransparency = 1
		cell.Position = UDim2.fromScale((i - 1) / #Config.OreOrder, 0)
		cell.Size = UDim2.fromScale(1 / #Config.OreOrder, 1)
		cell.Parent = oreRow
		local swatch = Instance.new("Frame")
		swatch.Name = "Swatch"
		swatch.AnchorPoint = Vector2.new(0, 0.5)
		swatch.Position = UDim2.fromScale(0, 0.5)
		swatch.Size = UDim2.fromScale(0.7, 0.7)
		swatch.SizeConstraint = Enum.SizeConstraint.RelativeYY
		swatch.BackgroundColor3 = Theme.Cells[(Config.Ores :: any)[oreId].cell].color
		swatch.BorderSizePixel = 0
		corner(swatch, 3)
		swatch.Parent = cell
		local count = label("Count", "0", {
			Position = UDim2.new(0.28, 0, 0, 0),
			Size = UDim2.fromScale(0.7, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		count.Parent = cell
		oreCounts[oreId] = count
	end

	-- Top right: coins and depth.
	local right = panel("Wallet", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromScale(0.22, 0.18),
	})
	local rightLimits = Instance.new("UISizeConstraint")
	rightLimits.MinSize = Vector2.new(160, 96)
	rightLimits.MaxSize = Vector2.new(300, 168)
	rightLimits.Parent = right
	right.Parent = gui

	local coinsLabel = label("Coins", "Coins 0", {
		Position = UDim2.fromScale(0.06, 0.04),
		Size = UDim2.fromScale(0.88, 0.3),
		TextColor3 = UI.coins,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	coinsLabel.Parent = right
	local barsLabel = label("Bars", "Bars 0", {
		Position = UDim2.fromScale(0.06, 0.36),
		Size = UDim2.fromScale(0.88, 0.2),
		TextColor3 = UI.bars,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	barsLabel.Parent = right
	local forgeLabel = label("Forge", "Forge empty", {
		Position = UDim2.fromScale(0.06, 0.57),
		Size = UDim2.fromScale(0.88, 0.2),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	forgeLabel.Parent = right
	local depthLabel = label("Depth", "", {
		Position = UDim2.fromScale(0.06, 0.78),
		Size = UDim2.fromScale(0.88, 0.18),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	depthLabel.Parent = right

	-- Just under the wallet: the next goal. A child of the wallet so it follows
	-- the wallet's size on every screen.
	local goal = Instance.new("Frame")
	goal.Name = "Goal"
	goal.Position = UDim2.new(0, 0, 1, 6)
	goal.Size = UDim2.new(1, 0, 0, 38)
	goal.BackgroundColor3 = UI.panel
	goal.BackgroundTransparency = UI.panelTransparency
	goal.BorderSizePixel = 0
	corner(goal, 8)
	goal.Parent = right
	local goalLabel = label("Text", "", {
		Position = UDim2.new(0.06, 0, 0, 3),
		Size = UDim2.new(0.88, 0, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	goalLabel.Parent = goal
	local goalBar, goalFill = bar("Progress", UI.coins, {
		Position = UDim2.new(0.06, 0, 0, 26),
		Size = UDim2.new(0.88, 0, 0, 6),
	})
	goalBar.Parent = goal

	-- Bottom centre: pack full, and above it a hint while a swing can't work.
	local packFull = label("PackFull", LoopText.packFull(), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -90),
		Size = UDim2.fromScale(0.5, 0.07),
		TextColor3 = UI.alert,
		TextStrokeTransparency = 0,
		Visible = false,
	})
	packFull.Parent = gui
	local hint = label("Hint", "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -140),
		Size = UDim2.fromScale(0.5, 0.06),
		TextColor3 = UI.warn,
		TextStrokeTransparency = 0,
		Visible = false,
	})
	hint.Parent = gui

	-- Top centre: messages from the server, newest at the bottom.
	local toasts = Instance.new("Frame")
	toasts.Name = "Toasts"
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.Position = UDim2.new(0.5, 0, 0, 12)
	toasts.Size = UDim2.fromScale(0.4, 0)
	toasts.AutomaticSize = Enum.AutomaticSize.Y
	toasts.BackgroundTransparency = 1
	local toastLimits = Instance.new("UISizeConstraint")
	toastLimits.MaxSize = Vector2.new(520, math.huge)
	toastLimits.Parent = toasts
	local toastList = Instance.new("UIListLayout")
	toastList.SortOrder = Enum.SortOrder.LayoutOrder
	toastList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastList.Padding = UDim.new(0, 6)
	toastList.Parent = toasts
	toasts.Parent = gui

	-- Middle: sell tally.
	local tally = panel("SellTally", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromScale(0.3, 0.05),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
	})
	local tallyLimits = Instance.new("UISizeConstraint")
	tallyLimits.MinSize = Vector2.new(220, 0)
	tallyLimits.Parent = tally
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = tally
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = tally
	tally.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")

	return {
		gui = gui,
		warmthLabel = warmthLabel,
		warmthFill = warmthFill,
		packLabel = packLabel,
		packFill = packFill,
		oreCounts = oreCounts,
		coinsLabel = coinsLabel,
		barsLabel = barsLabel,
		forgeLabel = forgeLabel,
		depthLabel = depthLabel,
		goalLabel = goalLabel,
		goalFill = goalFill,
		packFull = packFull,
		hint = hint,
		toasts = toasts,
		tally = tally,
	}
end

local function isPackFull(): boolean
	local count = player:GetAttribute("PackCount") or 0
	local capacity = player:GetAttribute("PackCapacity") or Config.Pack.baseCapacity
	return capacity > 0 and count >= capacity
end

local function bindPack(ui: { [string]: any })
	local function update()
		local count = player:GetAttribute("PackCount") or 0
		local capacity = player:GetAttribute("PackCapacity") or Config.Pack.baseCapacity
		local fraction = if capacity > 0 then math.clamp(count / capacity, 0, 1) else 0
		local full = isPackFull()
		ui.packLabel.Text = `Pack {count}/{capacity}`
		ui.packFill.Size = UDim2.fromScale(fraction, 1)
		ui.packFill.BackgroundColor3 = if full then UI.alert elseif fraction >= PACK_NEARLY_FULL then UI.warn else UI.pack
		ui.packFull.Visible = full
		for oreId, countLabel in ui.oreCounts do
			countLabel.Text = tostring(player:GetAttribute(`Ore_{oreId}`) or 0)
		end
	end
	-- The server sets Ore_<id> before PackCount, so one update per change is enough.
	player:GetAttributeChangedSignal("PackCount"):Connect(update)
	player:GetAttributeChangedSignal("PackCapacity"):Connect(update)
	update()
end

local function bindBarsAndForge(ui: { [string]: any })
	local function updateBars()
		ui.barsLabel.Text = LoopText.barsLine(player:GetAttribute("BarCount") or 0, player:GetAttribute("BarValue") or 0)
	end
	local function updateForge()
		local queued = player:GetAttribute("ForgeQueued") or 0
		local ready = player:GetAttribute("ForgeReady") or 0
		ui.forgeLabel.Text = LoopText.forgeLine(queued, ready, player:GetAttribute("ForgeSecondsLeft") or 0)
		ui.forgeLabel.TextColor3 = if ready > 0 then UI.good else UI.text
	end
	player:GetAttributeChangedSignal("BarCount"):Connect(updateBars)
	player:GetAttributeChangedSignal("BarValue"):Connect(updateBars)
	for _, name in { "ForgeQueued", "ForgeReady", "ForgeSecondsLeft" } do
		player:GetAttributeChangedSignal(name):Connect(updateForge)
	end
	updateBars()
	updateForge()
end

local KIND_COLOR = { good = UI.good, warn = UI.warn, info = UI.text }

local function bindToasts(ui: { [string]: any })
	local order = 0
	Remotes.get("Notify").OnClientEvent:Connect(function(text: any, kind: any)
		if type(text) ~= "string" then
			return
		end
		local holder: Frame = ui.toasts
		-- The same message again just restarts its timer instead of stacking.
		for _, old in holder:GetChildren() do
			if old:IsA("Frame") and old:GetAttribute("Text") == text then
				old:Destroy()
			end
		end
		local shown = {}
		for _, old in holder:GetChildren() do
			if old:IsA("Frame") then
				table.insert(shown, old)
			end
		end
		table.sort(shown, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		for i = 1, #shown - TOAST_MAX + 1 do
			shown[i]:Destroy()
		end

		order += 1
		local toast = panel(`Toast{order}`, {
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		})
		toast:SetAttribute("Text", text)
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 6)
		padding.PaddingBottom = UDim.new(0, 6)
		padding.PaddingLeft = UDim.new(0, 10)
		padding.PaddingRight = UDim.new(0, 10)
		padding.Parent = toast
		local line = Instance.new("TextLabel")
		line.Name = "Text"
		line.BackgroundTransparency = 1
		line.Size = UDim2.fromScale(1, 0)
		line.AutomaticSize = Enum.AutomaticSize.Y
		line.Font = UI.font
		line.TextSize = if (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize.Y < 500) then 15 else 18
		line.TextWrapped = true
		line.TextColor3 = KIND_COLOR[kind] or UI.text
		line.TextStrokeColor3 = UI.textShadow
		line.TextStrokeTransparency = 0.5
		line.Text = text
		line.Parent = toast
		toast.Parent = holder

		task.delay(TOAST_SECONDS, function()
			if toast.Parent then
				local fade = TweenInfo.new(0.3)
				TweenService:Create(toast, fade, { BackgroundTransparency = 1 }):Play()
				local out = TweenService:Create(line, fade, { TextTransparency = 1, TextStrokeTransparency = 1 })
				out.Completed:Once(function()
					toast:Destroy()
				end)
				out:Play()
			end
		end)
	end)
end

local function bindHeaterButton(ui: { [string]: any })
	local heaterButton = Instance.new("TextButton")
	heaterButton.Name = "HeaterButton"
	heaterButton.AnchorPoint = Vector2.new(1, 0.5)
	heaterButton.Position = UDim2.new(1, -12, 0.52, 0) -- below the wallet and goal, even on phones
	heaterButton.Size = UDim2.fromOffset(170, 60)
	heaterButton.BackgroundColor3 = UI.panel
	heaterButton.BackgroundTransparency = UI.panelTransparency
	heaterButton.BorderSizePixel = 0
	heaterButton.Font = UI.font
	heaterButton.TextSize = 15
	heaterButton.TextWrapped = true
	heaterButton.TextColor3 = UI.marker
	corner(heaterButton, 10)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = UI.marker
	stroke.Thickness = 2
	stroke.Parent = heaterButton
	heaterButton.Parent = ui.gui

	local function update()
		local spot = player:GetAttribute("HeaterSpot") or ""
		heaterButton.Text = LoopText.heaterButton(
			player:GetAttribute("HeaterStock") or 0,
			player:GetAttribute("FreeHeaterUsed") ~= true,
			player:GetAttribute("HeatersPlaced") or 0,
			Config,
			spot
		)
		-- Dimmed where a heater can't go; the text says why.
		local placeable = spot == ""
		heaterButton.TextTransparency = if placeable then 0 else 0.35
		stroke.Transparency = if placeable then 0 else 0.6
		heaterButton.Visible = player:GetAttribute("ClaimSlot") ~= nil
	end
	for _, name in { "HeaterStock", "FreeHeaterUsed", "HeatersPlaced", "ClaimSlot", "HeaterSpot" } do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	update()
	heaterButton.Activated:Connect(function()
		Remotes.get("PlaceHeater"):FireServer()
	end)

	-- Keyboard H and gamepad Y do the same; a corner tag shows the key.
	ContextActionService:BindAction("PlaceHeater", function(_, state)
		if state == Enum.UserInputState.Begin and player:GetAttribute("ClaimSlot") ~= nil then
			Remotes.get("PlaceHeater"):FireServer()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.H, Enum.KeyCode.ButtonY)
	local keyTag = label("Key", "H", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = UI.marker,
		BackgroundTransparency = 0,
		TextColor3 = UI.panel,
		TextStrokeTransparency = 1,
	})
	corner(keyTag, 4)
	keyTag.Parent = heaterButton
	local function showKey(inputType: Enum.UserInputType)
		if inputType == Enum.UserInputType.Touch then
			keyTag.Visible = false
		elseif string.find(inputType.Name, "Gamepad") then
			keyTag.Visible = true
			keyTag.Text = "Y"
		elseif inputType == Enum.UserInputType.Keyboard or string.find(inputType.Name, "Mouse") then
			keyTag.Visible = true
			keyTag.Text = "H"
		end
	end
	UserInputService.LastInputTypeChanged:Connect(showKey)
	showKey(UserInputService:GetLastInputType())
end

-- Shown at the bottom centre while a swing can't work (MiningController calls it).
local hintLabel: TextLabel? = nil
function HudController.setHint(text: string?)
	local hint = hintLabel
	if hint == nil then
		return
	end
	if text == nil then
		hint.Visible = false
	elseif hint.Text ~= text or not hint.Visible then
		hint.Text = text
		hint.Visible = true
	end
end

-- A label over a spot in the world that stays readable at any distance.
-- Anchored to an attachment in Terrain, so it works even when streaming
-- hasn't loaded the parts there.
local function makeMarker(name: string): (BillboardGui, TextLabel, Attachment)
	local anchor = Instance.new("Attachment")
	anchor.Name = `{name}MarkerAnchor`
	anchor.Parent = Workspace.Terrain

	local marker = Instance.new("BillboardGui")
	marker.Name = `{name}Marker`
	marker.Adornee = anchor
	marker.AlwaysOnTop = true
	marker.Size = UDim2.fromOffset(170, 36)
	marker.StudsOffset = Vector3.new(0, 4, 0)
	marker.LightInfluence = 0
	marker.Enabled = false
	local text = label("Text", "", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = UI.panelTransparency,
		BackgroundColor3 = UI.panel,
		TextColor3 = UI.marker,
	})
	corner(text, 8)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = UI.marker
	stroke.Thickness = 2
	stroke.Parent = text
	text.Parent = marker
	marker.Parent = player:WaitForChild("PlayerGui")
	return marker, text, anchor
end

HudController.makeMarker = makeMarker

local function bindMarkers()
	local forgeMarker, forgeText, forgeAnchor = makeMarker("Forge")
	local hearthMarker, hearthText, hearthAnchor = makeMarker("Hearth")

	local function farFrom(position: Vector3): boolean
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			return true
		end
		return (root.Position - position).Magnitude > MARKER_HIDE_WITHIN
	end

	local function forgePosition(): Vector3?
		local slot = player:GetAttribute("ClaimSlot")
		local slots = Workspace:FindFirstChild("ClaimSlots")
		if type(slot) ~= "number" or slots == nil then
			return nil
		end
		local folder = slots:FindFirstChild(`Slot{slot}`)
		local position = folder and folder:GetAttribute("ForgePosition")
		return if typeof(position) == "Vector3" then position else nil
	end

	local function hearthPosition(): Vector3?
		local town = Workspace:FindFirstChild("Town")
		local position = town and town:GetAttribute("HearthPosition")
		return if typeof(position) == "Vector3" then position else nil
	end

	task.spawn(function()
		while true do
			local ready = player:GetAttribute("ForgeReady") or 0
			local full = isPackFull()
			local forgeAt = forgePosition()
			if forgeAt and (ready > 0 or full) then
				forgeAnchor.WorldPosition = forgeAt
				forgeText.Text = LoopText.forgeMarker(ready, full)
				forgeMarker.Enabled = farFrom(forgeAt)
			else
				forgeMarker.Enabled = false
			end

			local barCount = player:GetAttribute("BarCount") or 0
			local hearthAt = hearthPosition()
			if hearthAt and barCount > 0 then
				hearthAnchor.WorldPosition = hearthAt
				hearthText.Text = LoopText.hearthMarker(barCount)
				hearthMarker.Enabled = farFrom(hearthAt)
			else
				hearthMarker.Enabled = false
			end
			task.wait(MARKER_CHECK_SECONDS)
		end
	end)
end

local function bindCoins(ui: { [string]: any })
	local shown = Instance.new("NumberValue")
	shown.Value = player:GetAttribute("Coins") or 0
	local function render()
		ui.coinsLabel.Text = `Coins {math.floor(shown.Value + 0.5)}`
	end
	shown.Changed:Connect(render)
	player:GetAttributeChangedSignal("Coins"):Connect(function()
		local target = player:GetAttribute("Coins") or 0
		TweenService:Create(shown, TweenInfo.new(COIN_COUNT_SECONDS, Enum.EasingStyle.Quad), { Value = target }):Play()
	end)
	render()
end

local function bindGoal(ui: { [string]: any })
	local function update()
		local levels: { [string]: number } = {}
		for _, track in Config.Upgrades.tracks do
			levels[track] = player:GetAttribute(`Up_{track}`) or 1
		end
		local pinned = player:GetAttribute("Goal")
		local cabin = player:GetAttribute("Cabin")
		local track, cost, needsCabin =
			Upgrades.nextGoal(levels, if type(pinned) == "string" then pinned else nil, Config, cabin == "searched")
		local coins = player:GetAttribute("Coins") or 0
		local nextLevel = if track then levels[track] + 1 else 0
		local fraction = if track and cost and cost > 0 then math.clamp(coins / cost, 0, 1) else 1
		if needsCabin then
			-- Only the cabin's levels are left: the bar fills as you dig toward it.
			local depth = Config.Cabin.minCell[3]
			ui.goalLabel.Text = LoopText.cabinGoal(depth, if type(cabin) == "string" then cabin else nil)
			fraction = if cabin == "thawed" then 1 else math.clamp((player:GetAttribute("Deepest") or 0) / depth, 0, 1)
		else
			ui.goalLabel.Text = LoopText.goalLine(track, nextLevel, coins, cost or 0)
		end
		ui.goalFill.Size = UDim2.fromScale(fraction, 1)
		ui.goalFill.BackgroundColor3 = if fraction >= 1 then UI.good else UI.coins
	end
	local watched = { "Coins", "Goal", "Cabin", "Deepest" }
	for _, track in Config.Upgrades.tracks do
		table.insert(watched, `Up_{track}`)
	end
	for _, name in watched do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	update()
end

local function bindDepth(ui: { [string]: any })
	local function update()
		local depth = player:GetAttribute("Depth")
		ui.depthLabel.Text = if depth == nil then "" else `Depth {depth}`
	end
	player:GetAttributeChangedSignal("Depth"):Connect(update)
	update()
end

local function playSound(id: string)
	if id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Parent = player:WaitForChild("PlayerGui")
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

local function fullScreenGui(name: string, displayOrder: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = displayOrder
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

local function bindWarmth(ui: { [string]: any })
	local frostGui = fullScreenGui("Frost", 0)
	local frost = Instance.new("Frame")
	frost.Name = "Overlay"
	frost.Size = UDim2.fromScale(1, 1)
	frost.BackgroundColor3 = UI.frost
	frost.BackgroundTransparency = 1
	frost.BorderSizePixel = 0
	frost.Parent = frostGui

	local warningAt = Config.Warmth.max * Config.Warmth.warningFraction
	local wasWarning = false

	local function update()
		local warmth = player:GetAttribute("Warmth") or Config.Warmth.max
		local fraction = math.clamp(warmth / Config.Warmth.max, 0, 1)
		local warning = warmth <= warningAt

		TweenService:Create(
			ui.warmthFill,
			TweenInfo.new(Config.Warmth.tickSeconds, Enum.EasingStyle.Linear),
			{ Size = UDim2.fromScale(fraction, 1) }
		):Play()
		ui.warmthFill.BackgroundColor3 = if warning then UI.warmthLow else UI.warmth

		-- Frost: invisible above the warning line, thickening to its max at zero.
		local frostAmount = if warning then 1 - warmth / warningAt else 0
		frost.BackgroundTransparency = 1 - frostAmount * (1 - FROST_MAX_OPACITY_TRANSPARENCY)

		if warning and not wasWarning then
			playSound(Theme.Sounds.warning)
		end
		wasWarning = warning
	end
	player:GetAttributeChangedSignal("Warmth"):Connect(update)
	update()

	-- The line above the bar: where you're warm, or how long the cold allows.
	local function updateLine()
		local zone = player:GetAttribute("WarmZone")
		local kind = if type(zone) == "string" and zone ~= "" then zone else nil
		local warmth = player:GetAttribute("Warmth") or Config.Warmth.max
		local timeLeft = Warmth.secondsLeft(warmth, player:GetAttribute("WarmthDrain") or 0)
		ui.warmthLabel.Text = LoopText.warmthLine(kind, if kind then nil else timeLeft)
		ui.warmthLabel.TextColor3 = if kind then UI.warmth else UI.frost
	end
	for _, name in { "Warmth", "WarmZone", "WarmthDrain" } do
		player:GetAttributeChangedSignal(name):Connect(updateLine)
	end
	updateLine()
end

local function bindBlackout()
	local blackoutGui = fullScreenGui("Blackout", 20)
	local cover = Instance.new("Frame")
	cover.Name = "Cover"
	cover.Size = UDim2.fromScale(1, 1)
	cover.BackgroundColor3 = Color3.new(0, 0, 0)
	cover.BackgroundTransparency = 1
	cover.BorderSizePixel = 0
	cover.Parent = blackoutGui
	local message = label("Message", BLACKOUT_MESSAGE, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.08),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	message.Parent = cover

	local running = 0
	Remotes.get("BlackedOut").OnClientEvent:Connect(function()
		running += 1
		local mine = running
		playSound(Theme.Sounds.blackout)
		local fadeIn = TweenInfo.new(BLACKOUT_FADE_IN)
		TweenService:Create(cover, fadeIn, { BackgroundTransparency = 0 }):Play()
		TweenService:Create(message, fadeIn, { TextTransparency = 0 }):Play()
		task.wait(BLACKOUT_FADE_IN + BLACKOUT_HOLD)
		if running ~= mine then
			return -- a newer blackout took over the fade
		end
		local fadeOut = TweenInfo.new(BLACKOUT_FADE_OUT)
		TweenService:Create(cover, fadeOut, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(message, fadeOut, { TextTransparency = 1 }):Play()
	end)
end

local function bindSellTally(ui: { [string]: any })
	local showToken = 0
	Remotes.get("SoldOre").OnClientEvent:Connect(function(summary)
		local tally: Frame = ui.tally
		for _, child in tally:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end

		-- The server only sends this after a sale; an empty sale is a Notify instead.
		local lines = {}
		for _, line in summary.lines do
			table.insert(lines, `{line.oreId} bar ×{line.count}   {line.subtotal}`)
		end
		table.insert(lines, `Total {summary.total}`)
		local totalAt = #lines
		if type(summary.goal) == "string" then
			table.insert(lines, summary.goal)
		end
		for i, text in lines do
			local isTotal = i == totalAt and summary.total > 0
			label(`Line{i}`, text, {
				LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, 24),
				TextColor3 = if isTotal then UI.coins elseif i > totalAt then UI.good else UI.text,
			}).Parent = tally
		end

		tally.Visible = true
		showToken += 1
		local myToken = showToken
		task.delay(TALLY_SECONDS, function()
			if showToken == myToken then
				tally.Visible = false
			end
		end)
	end)
end

function HudController.start()
	local ui = buildGui()
	HudController.gui = ui.gui
	HudController.warmthFill = ui.warmthFill
	hintLabel = ui.hint
	bindPack(ui)
	bindBarsAndForge(ui)
	bindCoins(ui)
	bindDepth(ui)
	bindGoal(ui)
	bindSellTally(ui)
	bindToasts(ui)
	bindMarkers()
	bindHeaterButton(ui)
	bindWarmth(ui)
	bindBlackout()
end

return HudController
