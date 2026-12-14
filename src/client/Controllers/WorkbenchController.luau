--!strict
-- The Workbench screen. Opens when the server says so (OpenWorkbench, after you
-- use your own Workbench's prompt) and closes with its X, or by itself when
-- you walk away.
--
-- One row per track (Pick, Pack, Coat, Forge): level, what the next level
-- does (the number, then what it means in play: swings saved, how long the
-- cold allows, ore carried, smelting time), and a Buy button with the price
-- (or how many more coins you need). "Set as goal" pins the track as the
-- HUD's goal; the goal's row is outlined. From level 3, Pick, Pack and Coat
-- show their two forks; tap one to choose it (free to swap). Levels 4 and 5
-- show "Needs cabin" until the Supply Cabin is searched, and a line under the
-- rows says where the cabin stands. A last row explains heaters. Everything
-- shown comes from player attributes (Coins, Up_<track>, Fork_<track>, Goal,
-- Deepest, PackCapacity, HeaterStock, HeatersPlaced, Cabin); the server
-- checks every purchase.
--
-- A level bought flashes its row green (with the upgrade sound, if set). On a
-- gamepad the screen opens with the first Buy button selected and B closes it.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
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
local WorldGen = require(ReplicatedStorage.Shared.Logic.WorldGen)

local WorkbenchController = {}

local player = Players.LocalPlayer
local UI = Theme.UI
local U = Config.Upgrades
local FORKS: { [string]: { string } } = U.forks :: any

local CLOSE_DISTANCE = 24 -- studs from the Workbench
local FLASH_SECONDS = 0.6
local ROW_TRANSPARENCY = 0.3
local DARK_TEXT = Color3.fromRGB(25, 32, 45)

type Row = {
	frame: Frame,
	title: TextLabel,
	effect: TextLabel,
	benefit: TextLabel,
	goalButton: TextButton,
	goalStroke: UIStroke,
	buy: TextButton,
	forkHint: TextLabel?,
	forkButtons: { [string]: TextButton },
	forkLine: Frame?,
}

local gui: ScreenGui
local coinsLabel: TextLabel
local cabinLabel: TextLabel
local heaterLabel: TextLabel
local rows: { [string]: Row } = {}
local shownLevels: { [string]: number } = {}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.Parent = parent
end

local function textSize(normal: number): number
	local camera = Workspace.CurrentCamera
	local small = camera ~= nil and camera.ViewportSize.Y < 500
	return if small then normal - 3 else normal
end

local function text(name: string, value: string, size: number, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Text = value
	l.BackgroundTransparency = 1
	l.Font = UI.font
	l.TextSize = textSize(size)
	l.TextColor3 = UI.text
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	for key, v in props or {} do
		(l :: any)[key] = v
	end
	return l
end

local function button(name: string, props: { [string]: any }): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = true
	b.Font = UI.font
	b.TextSize = textSize(16)
	b.TextWrapped = true
	b.BorderSizePixel = 0
	for key, v in props do
		(b :: any)[key] = v
	end
	corner(b, 8)
	return b
end

local function buildRow(track: string, order: number, parent: Instance): Row
	local frame = Instance.new("Frame")
	frame.Name = `Row_{track}`
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, -8, 0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = UI.barBack
	frame.BackgroundTransparency = ROW_TRANSPARENCY
	frame.BorderSizePixel = 0
	corner(frame, 8)
	padding(frame, 8)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = frame
	frame.Parent = parent

	-- Top line: title and effect on the left, Buy on the right.
	local top = Instance.new("Frame")
	top.Name = "Top"
	top.LayoutOrder = 1
	top.BackgroundTransparency = 1
	top.Size = UDim2.new(1, 0, 0, 48)
	top.Parent = frame
	local title = text("Title", track, 18, { Size = UDim2.new(1, -132, 0, 24) })
	title.Parent = top
	local effect = text("Effect", "", 14, {
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, -132, 0, 24),
		TextColor3 = UI.text,
		TextTransparency = 0.15,
	})
	effect.Parent = top
	local buy = button("Buy", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(124, 44),
		Text = "",
	})
	buy.Parent = top
	buy.Activated:Connect(function()
		Remotes.get("BuyUpgrade"):FireServer(track)
	end)

	-- Second line: what the next level means in play, and the goal toggle.
	local detail = Instance.new("Frame")
	detail.Name = "Detail"
	detail.LayoutOrder = 2
	detail.BackgroundTransparency = 1
	detail.Size = UDim2.new(1, 0, 0, 0)
	detail.AutomaticSize = Enum.AutomaticSize.Y
	detail.Parent = frame
	local benefit = text("Benefit", "", 14, {
		Size = UDim2.new(1, -112, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextColor3 = UI.good,
	})
	benefit.Parent = detail
	local goalButton = button("Goal", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(104, 32),
		Text = "",
		TextSize = textSize(14),
		BackgroundColor3 = UI.barBack,
		TextColor3 = UI.text,
	})
	goalButton.Parent = detail
	goalButton.Activated:Connect(function()
		Remotes.get("SetGoal"):FireServer(track)
	end)
	local goalStroke = Instance.new("UIStroke")
	goalStroke.Name = "GoalOutline"
	goalStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	goalStroke.Color = UI.coins
	goalStroke.Thickness = 2
	goalStroke.Enabled = false
	goalStroke.Parent = frame

	local row: Row = {
		frame = frame,
		title = title,
		effect = effect,
		benefit = benefit,
		goalButton = goalButton,
		goalStroke = goalStroke,
		buy = buy,
		forkButtons = {},
		forkHint = nil,
		forkLine = nil,
	}

	local forks = FORKS[track]
	if forks then
		local hint = text(
			"ForkHint",
			`At level {U.forkLevel}, choose: {LoopText.forkName(forks[1])} or {LoopText.forkName(forks[2])}`,
			14,
			{ LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextTransparency = 0.25 }
		)
		hint.Parent = frame
		row.forkHint = hint

		local line = Instance.new("Frame")
		line.Name = "Forks"
		line.LayoutOrder = 4
		line.BackgroundTransparency = 1
		line.Size = UDim2.new(1, 0, 0, 0)
		line.AutomaticSize = Enum.AutomaticSize.Y
		line.Parent = frame
		row.forkLine = line
		local lineList = Instance.new("UIListLayout")
		lineList.FillDirection = Enum.FillDirection.Horizontal
		lineList.Padding = UDim.new(0, 8)
		lineList.Parent = line
		for i, forkId in forks do
			local b = button(forkId, {
				LayoutOrder = i,
				Size = UDim2.new(0.5, -4, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Text = `{LoopText.forkName(forkId)}\n{LoopText.forkText(forkId)}`,
				TextSize = textSize(14),
			})
			padding(b, 6)
			local stroke = Instance.new("UIStroke")
			stroke.Name = "Selected"
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Color = UI.marker
			stroke.Thickness = 3
			stroke.Parent = b
			b.Parent = line
			b.Activated:Connect(function()
				Remotes.get("ChooseFork"):FireServer(track, forkId)
			end)
			row.forkButtons[forkId] = b
		end
	end
	return row
end

local function playSound(id: string)
	if id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Parent = gui
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

-- A level was just bought: the row lights up green and fades back.
local function flash(row: Row)
	row.frame.BackgroundColor3 = UI.good
	row.frame.BackgroundTransparency = 0.1
	TweenService:Create(row.frame, TweenInfo.new(FLASH_SECONDS), {
		BackgroundColor3 = UI.barBack,
		BackgroundTransparency = ROW_TRANSPARENCY,
	}):Play()
	playSound(Theme.Sounds.upgrade)
end

-- The deepest band the player has mined in (1 for a new player).
local function deepestBand(): number
	local deepest = player:GetAttribute("Deepest")
	local z = if type(deepest) == "number" then math.clamp(math.floor(deepest), 0, Config.Grid.depth - 1) else 0
	return WorldGen.bandIndexAt(z, Config)
end

local function refresh()
	local coins = player:GetAttribute("Coins") or 0
	coinsLabel.Text = `Coins {coins}`

	local levels: { [string]: number } = {}
	for _, track in U.tracks do
		levels[track] = player:GetAttribute(`Up_{track}`) or 1
	end
	local pinned = player:GetAttribute("Goal")
	local cabin = player:GetAttribute("Cabin")
	local searched = cabin == "searched"
	local goal = Upgrades.nextGoal(levels, if type(pinned) == "string" then pinned else nil, Config, searched)
	local band = deepestBand()

	for _, track in U.tracks do
		local row = rows[track]
		local level = levels[track]
		if shownLevels[track] ~= nil and level > shownLevels[track] and gui.Enabled then
			flash(row)
		end
		shownLevels[track] = level
		row.title.Text = `{track}  ·  level {level}/{U.maxLevel}`
		local cost = Upgrades.costToNext(level, Config)
		row.goalStroke.Enabled = goal == track
		if cost == nil then
			row.effect.Text = Upgrades.effectText(track, level, Config)
			row.benefit.Text = "Top level"
			row.goalButton.Visible = false
			row.buy.Text = "Max"
			row.buy.BackgroundColor3 = UI.barBack
			row.buy.TextColor3 = UI.text
		else
			row.effect.Text = `{Upgrades.effectText(track, level, Config)}  →  {Upgrades.effectText(track, level + 1, Config)}`
			local fork = player:GetAttribute(`Fork_{track}`)
			row.benefit.Text = Upgrades.benefitText(track, level, Config, {
				fork = if type(fork) == "string" then fork else nil,
				deepestBand = band,
				packCapacity = player:GetAttribute("PackCapacity"),
			})
			local isPinned = pinned == track
			local locked = Upgrades.isLocked(level, searched, Config)
			row.goalButton.Visible = not locked -- a level waiting for the Supply Cabin can't be the goal
			row.goalButton.Text = LoopText.goalButton(isPinned)
			row.goalButton.BackgroundColor3 = if isPinned then UI.coins else UI.barBack
			row.goalButton.TextColor3 = if isPinned then DARK_TEXT else UI.text
			local affordable = coins >= cost and not locked
			if locked then
				row.buy.Text = `{LoopText.lockedButton()}\n{cost}`
			else
				row.buy.Text = if affordable then `Buy  {cost}` else `Buy  {cost}\n{cost - coins} more`
			end
			row.buy.BackgroundColor3 = if affordable then UI.good else UI.barBack
			row.buy.TextColor3 = if affordable then DARK_TEXT else UI.text
		end

		local forked = level >= U.forkLevel
		if row.forkHint then
			row.forkHint.Visible = not forked
		end
		if row.forkLine then
			row.forkLine.Visible = forked
			local chosen = player:GetAttribute(`Fork_{track}`) or ""
			for forkId, b in row.forkButtons do
				local selected = chosen == forkId
				b.BackgroundColor3 = if selected then UI.panel else UI.barBack
				b.TextColor3 = if selected then UI.marker else UI.text
				local stroke = b:FindFirstChild("Selected")
				if stroke and stroke:IsA("UIStroke") then
					stroke.Enabled = selected
				end
			end
		end
	end

	cabinLabel.Text = LoopText.cabinStatus(if type(cabin) == "string" then cabin else "frozen", Config.Cabin.minCell[3])
	cabinLabel.TextColor3 = if searched then UI.good else UI.marker

	local placed = player:GetAttribute("HeatersPlaced") or 0
	local stock = player:GetAttribute("HeaterStock") or 0
	heaterLabel.Text = `Heaters: {placed} placed, {stock} carried (up to {Config.Heaters.limit}). `
		.. "Stand in your tunnel and press the heater button to place one. "
		.. "Each warms and thaws the ice around it."
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Workbench"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.62, 0.8)
	panel.BackgroundColor3 = UI.panel
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	corner(panel, 12)
	padding(panel, 10)
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(300, 220)
	limits.MaxSize = Vector2.new(620, 540)
	limits.Parent = panel
	panel.Parent = gui

	text("Title", "Workbench", 22, { Size = UDim2.new(0.5, 0, 0, 40) }).Parent = panel
	coinsLabel = text("Coins", "", 18, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -52, 0, 0),
		Size = UDim2.new(0.5, -60, 0, 40),
		TextColor3 = UI.coins,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	coinsLabel.Parent = panel
	local close = button("Close", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(44, 40),
		Text = "X",
		BackgroundColor3 = UI.barBack,
		TextColor3 = UI.text,
	})
	close.Parent = panel
	close.Activated:Connect(function()
		WorkbenchController.close()
	end)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Rows"
	scroll.Position = UDim2.fromOffset(0, 48)
	scroll.Size = UDim2.new(1, 0, 1, -48)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = panel
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = scroll

	for i, track in U.tracks do
		rows[track] = buildRow(track, i, scroll)
	end
	cabinLabel = text("Cabin", "", 14, {
		LayoutOrder = #U.tracks + 1,
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	cabinLabel.Parent = scroll
	heaterLabel = text("Heaters", "", 14, {
		LayoutOrder = #U.tracks + 2,
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextTransparency = 0.15,
	})
	heaterLabel.Parent = scroll

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function workbenchPosition(): Vector3?
	local slot = player:GetAttribute("ClaimSlot")
	local slots = Workspace:FindFirstChild("ClaimSlots")
	if type(slot) ~= "number" or slots == nil then
		return nil
	end
	local folder = slots:FindFirstChild(`Slot{slot}`)
	local position = folder and folder:GetAttribute("WorkbenchPosition")
	return if typeof(position) == "Vector3" then position else nil
end

local function usingGamepad(): boolean
	return string.find(UserInputService:GetLastInputType().Name, "Gamepad") ~= nil
end

function WorkbenchController.close()
	if not gui.Enabled then
		return
	end
	gui.Enabled = false
	ContextActionService:UnbindAction("CloseWorkbench")
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
end

local function open()
	refresh()
	if gui.Enabled then
		return
	end
	gui.Enabled = true
	-- Gamepad: B closes, and the first Buy button starts selected.
	ContextActionService:BindActionAtPriority("CloseWorkbench", function(_, state)
		if state == Enum.UserInputState.Begin then
			WorkbenchController.close()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	if usingGamepad() then
		GuiService.SelectedObject = rows[U.tracks[1]].buy
	end
end

local function watchDistance()
	task.spawn(function()
		while true do
			task.wait(0.5)
			if gui.Enabled then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local bench = workbenchPosition()
				local near = root ~= nil
					and root:IsA("BasePart")
					and bench ~= nil
					and (root.Position - bench).Magnitude <= CLOSE_DISTANCE
				if not near then
					WorkbenchController.close()
				end
			end
		end
	end)
end

function WorkbenchController.start()
	build()
	local watched = { "Coins", "HeaterStock", "HeatersPlaced", "Goal", "Deepest", "PackCapacity", "Cabin" }
	for _, track in U.tracks do
		table.insert(watched, `Up_{track}`)
		table.insert(watched, `Fork_{track}`)
	end
	for _, name in watched do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()

	Remotes.get("OpenWorkbench").OnClientEvent:Connect(open)
	watchDistance()
end

return WorkbenchController
