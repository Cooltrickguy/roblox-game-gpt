--!strict
-- The on-screen HUD. Everything it shows comes from the server, through
-- player attributes (Coins, PackCount, PackCapacity, Warmth, Depth) and the
-- SoldOre remote.
--
--   top left      warmth bar, pack meter
--   top right     coins (counts up when they change), depth
--   bottom centre "Pack full — head home"
--   middle        sell tally for a few seconds after selling

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local HudController = {}

local player = Players.LocalPlayer
local UI = Theme.UI

local MIN_TEXT = 14
local MAX_TEXT = 28
local TALLY_SECONDS = 3
local COIN_COUNT_SECONDS = 0.5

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

	-- Top left: warmth and pack.
	local left = panel("Status", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 12, 0, 12),
		Size = UDim2.fromScale(0.26, 0.14),
	})
	local leftLimits = Instance.new("UISizeConstraint")
	leftLimits.MinSize = Vector2.new(190, 74)
	leftLimits.MaxSize = Vector2.new(360, 130)
	leftLimits.Parent = left
	left.Parent = gui

	label("WarmthLabel", "Warmth", {
		Position = UDim2.fromScale(0.05, 0.06),
		Size = UDim2.fromScale(0.9, 0.24),
		TextXAlignment = Enum.TextXAlignment.Left,
	}).Parent = left
	local warmthBar, warmthFill = bar("WarmthBar", UI.warmth, {
		Position = UDim2.fromScale(0.05, 0.32),
		Size = UDim2.fromScale(0.9, 0.16),
	})
	warmthBar.Parent = left

	local packLabel = label("PackLabel", "Pack 0/0", {
		Position = UDim2.fromScale(0.05, 0.54),
		Size = UDim2.fromScale(0.9, 0.24),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	packLabel.Parent = left
	local packBar, packFill = bar("PackBar", UI.pack, {
		Position = UDim2.fromScale(0.05, 0.8),
		Size = UDim2.fromScale(0.9, 0.12),
	})
	packBar.Parent = left

	-- Top right: coins and depth.
	local right = panel("Wallet", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromScale(0.2, 0.11),
	})
	local rightLimits = Instance.new("UISizeConstraint")
	rightLimits.MinSize = Vector2.new(140, 60)
	rightLimits.MaxSize = Vector2.new(280, 110)
	rightLimits.Parent = right
	right.Parent = gui

	local coinsLabel = label("Coins", "Coins 0", {
		Position = UDim2.fromScale(0.06, 0.06),
		Size = UDim2.fromScale(0.88, 0.5),
		TextColor3 = UI.coins,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	coinsLabel.Parent = right
	local depthLabel = label("Depth", "", {
		Position = UDim2.fromScale(0.06, 0.58),
		Size = UDim2.fromScale(0.88, 0.36),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	depthLabel.Parent = right

	-- Bottom centre: pack full.
	local packFull = label("PackFull", "Pack full — head home", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -90),
		Size = UDim2.fromScale(0.5, 0.07),
		TextColor3 = UI.alert,
		TextStrokeTransparency = 0,
		Visible = false,
	})
	packFull.Parent = gui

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
		warmthFill = warmthFill,
		packLabel = packLabel,
		packFill = packFill,
		coinsLabel = coinsLabel,
		depthLabel = depthLabel,
		packFull = packFull,
		tally = tally,
	}
end

local function bindPack(ui: { [string]: any })
	local function update()
		local count = player:GetAttribute("PackCount") or 0
		local capacity = player:GetAttribute("PackCapacity") or Config.Pack.baseCapacity
		ui.packLabel.Text = `Pack {count}/{capacity}`
		ui.packFill.Size = UDim2.fromScale(if capacity > 0 then math.clamp(count / capacity, 0, 1) else 0, 1)
		ui.packFull.Visible = capacity > 0 and count >= capacity
	end
	player:GetAttributeChangedSignal("PackCount"):Connect(update)
	player:GetAttributeChangedSignal("PackCapacity"):Connect(update)
	update()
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

local function bindDepth(ui: { [string]: any })
	local function update()
		local depth = player:GetAttribute("Depth")
		ui.depthLabel.Text = if depth == nil then "" else `Depth {depth}`
	end
	player:GetAttributeChangedSignal("Depth"):Connect(update)
	update()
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

		local lines = {}
		if summary.total == 0 then
			table.insert(lines, "Nothing to sell yet")
		else
			for _, line in summary.lines do
				table.insert(lines, `{line.oreId} ×{line.count}   {line.subtotal}`)
			end
			table.insert(lines, `Total {summary.total}`)
		end
		for i, text in lines do
			local isTotal = i == #lines and summary.total > 0
			label(`Line{i}`, text, {
				LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, 24),
				TextColor3 = if isTotal then UI.coins else UI.text,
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
	bindPack(ui)
	bindCoins(ui)
	bindDepth(ui)
	bindSellTally(ui)
end

return HudController
