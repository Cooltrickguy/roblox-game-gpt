--!strict
-- The screen's mood: a client-only colour grade and haze. While you're warm
-- (town, a camp or a heater) the picture is clear and a little amber; in the
-- cold it turns bluer and hazier the deeper you are (Logic/Warmth.mood picks
-- the Theme.Mood entry). It reads the WarmZone and Depth attributes the
-- server publishes, so it never decides anything itself.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Warmth = require(ReplicatedStorage.Shared.Logic.Warmth)
local WorldGen = require(ReplicatedStorage.Shared.Logic.WorldGen)

local MoodController = {}

local player = Players.LocalPlayer
local MOODS: { [string]: any } = Theme.Mood :: any

local function moodNow(): string
	local zone = player:GetAttribute("WarmZone")
	local kind = if type(zone) == "string" and zone ~= "" then zone else nil
	local depth = player:GetAttribute("Depth")
	local band: number? = nil
	if type(depth) == "number" then
		band = WorldGen.bandIndexAt(math.clamp(math.floor(depth), 0, Config.Grid.depth - 1), Config)
	end
	return Warmth.mood(kind, band)
end

function MoodController.start()
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "HearthfrontMood"
	grade.Parent = Lighting

	-- Use the place's own Atmosphere if it has one; otherwise add ours.
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air == nil then
		local made = Instance.new("Atmosphere")
		made.Name = "HearthfrontAir"
		made.Color = Theme.Mood.atmosphereColor
		made.Decay = Theme.Mood.atmosphereColor
		made.Glare = 0
		made.Haze = 0
		made.Parent = Lighting
		air = made
	end

	local current = ""
	local function update()
		local mood = moodNow()
		if mood == current then
			return
		end
		current = mood
		local look = MOODS[mood] or MOODS.cold1
		local info = TweenInfo.new(Theme.Mood.seconds, Enum.EasingStyle.Sine)
		TweenService:Create(grade, info, {
			TintColor = look.tint,
			Saturation = look.saturation,
			Brightness = look.brightness,
		}):Play()
		if air then
			TweenService:Create(air, info, { Density = look.density }):Play()
		end
	end
	for _, name in { "WarmZone", "Depth" } do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	update()
end

return MoodController
