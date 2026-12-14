--!strict
-- A small "DEV" panel of test buttons, shown only when playing in Studio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DevPanel = {}

-- { button text, DevAction name }
DevPanel.BUTTONS = {
	{ "Fill pack", "FillPack" },
	{ "Empty pack", "EmptyPack" },
	{ "+500 coins", "AddCoins" },
	{ "Warmth 10%", "Warmth10" },
	{ "Smelt now", "SmeltNow" },
	{ "+1 heater's cost", "HeaterCost" },
	{ "All tracks +1", "LevelUp" },
	{ "Thaw cabin", "ThawCabin" },
	{ "Refreeze cabin", "ResetExplore" },
}

function DevPanel.start()
	if not RunService:IsStudio() then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "DevPanel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.AnchorPoint = Vector2.new(0, 1)
	frame.Position = UDim2.new(0, 12, 1, -12)
	frame.Size = UDim2.fromOffset(150, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = Theme.UI.devPanel
	frame.BackgroundTransparency = 0.2
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = frame

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = frame

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.LayoutOrder = 0
	title.Size = UDim2.new(1, 0, 0, 20)
	title.BackgroundTransparency = 1
	title.Font = Theme.UI.font
	title.TextSize = 16
	title.TextColor3 = Theme.UI.text
	title.Text = "DEV"
	title.Parent = frame

	for i, entry in DevPanel.BUTTONS do
		local button = Instance.new("TextButton")
		button.Name = entry[2]
		button.LayoutOrder = i
		button.Size = UDim2.new(1, 0, 0, 30)
		button.BackgroundColor3 = Theme.UI.panel
		button.BorderSizePixel = 0
		button.Font = Theme.UI.font
		button.TextSize = 15
		button.TextColor3 = Theme.UI.text
		button.Text = entry[1]
		button.Parent = frame
		button.Activated:Connect(function()
			Remotes.get("DevAction"):FireServer(entry[2])
		end)
	end

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return DevPanel
