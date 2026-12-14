--!strict
-- Ore Sense (a Pack fork): ore hidden in the ice close to you glows through it.
--
-- A few times a second, for each player with Ore Sense standing in their own
-- claim, the server lists the ore cells within Config.Pack.oreSenseRadiusBlocks
-- that aren't exposed yet, and sends their positions with OreSense. The client
-- draws the markers. An empty list clears them. The server already knows every
-- cell, so the client is never sent the whole claim.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Grid = require(ReplicatedStorage.Shared.Logic.Grid)
local Mining = require(ReplicatedStorage.Shared.Logic.Mining)
local ClaimService = require(script.Parent.ClaimService)
local UpgradeService = require(script.Parent.UpgradeService)
local ClaimGeometry = require(script.Parent.Parent.World.ClaimGeometry)

local OreSenseService = {}

local DIMS = Config.Grid
local RADIUS = Config.Pack.oreSenseRadiusBlocks

local lastSent: { [Player]: string } = {}

export type Sensed = { position: Vector3, cellType: number }

-- Hidden ore near the player, and a key that changes when the list does.
function OreSenseService.scan(player: Player): ({ Sensed }, string)
	local claim = ClaimService.getClaimOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if claim == nil or root == nil or not root:IsA("BasePart") then
		return {}, ""
	end
	local cx, cy, cz = ClaimGeometry.worldToCell(claim.origin, root.Position, Config)
	if cz < -1 or cz > DIMS.depth then
		return {}, ""
	end
	local found: { Sensed } = {}
	local keys = {}
	for z = cz - RADIUS, cz + RADIUS do
		for y = cy - RADIUS, cy + RADIUS do
			for x = cx - RADIUS, cx + RADIUS do
				local dx, dy, dz = x - cx, y - cy, z - cz
				if dx * dx + dy * dy + dz * dz <= RADIUS * RADIUS and Grid.inBounds(DIMS, x, y, z) then
					local index = Grid.index(DIMS, x, y, z)
					if not claim.mined[index] and claim.parts[index] == nil then
						local cellType = ClaimService.cellTypeAt(claim, index)
						if Mining.oreOf(cellType, Config) then
							local position = ClaimGeometry.cellCFrame(claim.origin, x, y, z, Config).Position
							table.insert(found, { position = position, cellType = cellType })
							table.insert(keys, index)
						end
					end
				end
			end
		end
	end
	return found, table.concat(keys, ",")
end

local function tick()
	for _, player in Players:GetPlayers() do
		local list: { Sensed }, key = {}, ""
		if UpgradeService.forkOf(player, "Pack") == "OreSense" then
			list, key = OreSenseService.scan(player)
		end
		if lastSent[player] ~= key then
			lastSent[player] = key
			Remotes.get("OreSense"):FireClient(player, list)
		end
	end
end

function OreSenseService.start()
	Players.PlayerRemoving:Connect(function(player)
		lastSent[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.Pack.oreSenseSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[OreSenseService] tick failed: {err}`)
			end
		end
	end)
end

return OreSenseService
