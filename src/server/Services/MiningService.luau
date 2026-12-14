--!strict
-- Checks and applies mining hits. The client only says "I hit block <index>
-- in claim <slot>"; the server decides whether that hit counts.
--
-- A hit counts only if: the numbers are whole, it's the player's own claim,
-- the block is exposed, the player is within reach, and they aren't swinging
-- faster than the swing interval allows. Anything else is silently ignored.
--
-- Damage per swing comes from the Pick track (and Ice Breaker); blocks inside
-- a heater's radius are thawed and need fewer hits. With the Wide Swing fork
-- each hit also chips the exposed blocks on either side of the target.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Grid = require(ReplicatedStorage.Shared.Logic.Grid)
local Mining = require(ReplicatedStorage.Shared.Logic.Mining)
local ClaimService = require(script.Parent.ClaimService)
local EconomyService = require(script.Parent.EconomyService)
local UpgradeService = require(script.Parent.UpgradeService)
local BlockFactory = require(script.Parent.Parent.World.BlockFactory)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

local MiningService = {}

local DIMS = Config.Grid
local BLOCK = DIMS.blockSize
local REACH = Config.Mining.reachBlocks * BLOCK + Config.Mining.reachToleranceStuds
local MIN_SWING_GAP = Config.Mining.swingInterval * 0.8
local WHITE = Color3.new(1, 1, 1)

local lastAcceptedHit: { [Player]: number } = {}
local hitsByPart: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any

local function isWholeNumber(value: any): boolean
	return type(value) == "number" and value == math.floor(value) and math.abs(value) < 2 ^ 31
end

local function livingRoot(player: Player): BasePart?
	local character = player.Character
	if character == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root
end

-- Changes nothing. Returns false and the reason on the first rule broken.
function MiningService.checkHit(player: Player, slot: any, index: any, now: number): (boolean, string?)
	if not isWholeNumber(slot) or not isWholeNumber(index) then
		return false, "slot and index must be whole numbers"
	end
	local claim = ClaimService.getClaimBySlot(slot)
	if claim == nil or claim.owner ~= player then
		return false, "not the player's claim"
	end
	local part = claim.parts[index]
	if part == nil then
		return false, "no exposed block there"
	end
	local _, _, z = Grid.coords(DIMS, index)
	if Mining.hardnessOf(ClaimService.cellTypeAt(claim, index), z, Config) == nil then
		return false, "that block can't be mined (the Supply Cabin)"
	end
	local root = livingRoot(player)
	if root == nil then
		return false, "no living character"
	end
	if (root.Position - part.Position).Magnitude > REACH then
		return false, "out of reach"
	end
	local last = lastAcceptedHit[player]
	if last ~= nil and now - last < MIN_SWING_GAP then
		return false, "swinging too fast"
	end
	return true, nil
end

-- One hit on one exposed block: crack it, or break it and collect any ore.
local function hitBlock(player: Player, claim: ClaimService.Claim, index: number)
	local part = claim.parts[index]
	if part == nil then
		return
	end
	local cellType = ClaimService.cellTypeAt(claim, index)
	local _, _, z = Grid.coords(DIMS, index)
	local thawed = ClaimService.isThawed(claim, index)
	local needed = Mining.hitsFor(cellType, z, UpgradeService.pickDamage(player, z), thawed, Config)
	if needed == nil then
		return -- the Supply Cabin (Wide Swing can reach it from the side)
	end
	local hits = (hitsByPart[part] or 0) + 1

	if hits < needed then
		hitsByPart[part] = hits
		local fraction = hits / needed
		local size = BLOCK * (1 - Config.Mining.crackShrink * fraction)
		part.Size = Vector3.new(size, size, size)
		local glow = ClaimService.isGlowing(claim, index)
		part.Color = BlockFactory.lookOf(cellType, thawed, glow).color:Lerp(WHITE, 0.4 * fraction)
		return
	end

	hitsByPart[part] = nil
	local position = part.Position
	local oreId = Mining.oreOf(cellType, Config)
	-- A full pack still breaks the block; the ore just isn't collected.
	local collected = oreId ~= nil and EconomyService.addOre(player, oreId, 1) == 1
	ClaimService.mineCell(claim, index)
	UpgradeService.noteDepth(player, z)
	Remotes.get("BlockBroken"):FireAllClients(position, cellType, collected, player)
end

local function applyHit(player: Player, slot: number, index: number)
	local claim = ClaimService.getClaimBySlot(slot) :: ClaimService.Claim
	hitBlock(player, claim, index)
	if UpgradeService.forkOf(player, "Pick") == "WideSwing" then
		local x, y, z = Grid.coords(DIMS, index)
		for _, dx in { -1, 1 } do
			if Grid.inBounds(DIMS, x + dx, y, z) then
				hitBlock(player, claim, Grid.index(DIMS, x + dx, y, z))
			end
		end
	end
end

local function registerChecks()
	local function expectRejected(ok: boolean, label: string)
		assert(ok == false, `{label} was accepted`)
	end

	local function faceBlocksByDistance(player: Player, claim: ClaimService.Claim): { number }
		local root = livingRoot(player)
		assert(root, "player has no living character")
		local face = {}
		for index, part in claim.parts do
			local _, _, z = Grid.coords(DIMS, index)
			if z == 0 then
				table.insert(face, { index = index, distance = (part.Position - root.Position).Magnitude })
			end
		end
		table.sort(face, function(a, b)
			return a.distance < b.distance
		end)
		local indices = {}
		for _, entry in face do
			table.insert(indices, entry.index)
		end
		assert(#indices >= 2, "not enough face blocks to test with")
		return indices
	end

	SelfCheck.add("mining rejects bad hits", function(player)
		local claim = ClaimService.getClaimOf(player)
		assert(claim, "player has no claim")
		local now = os.clock() + 10
		local face = faceBlocksByDistance(player, claim)
		local otherSlot = claim.slot % Config.World.claimCount + 1

		expectRejected(MiningService.checkHit(player, "x", {}, now), "garbage arguments")
		expectRejected(MiningService.checkHit(player, 1.5, 1, now), "a fractional slot")
		expectRejected(MiningService.checkHit(player, otherSlot, face[1], now), "another slot")
		expectRejected(MiningService.checkHit(player, claim.slot, Grid.index(DIMS, 11, 0, 40), now), "a hidden block")
		expectRejected(MiningService.checkHit(player, claim.slot, face[#face], now), "the farthest face block")
		for index in claim.parts do
			if ClaimService.cellTypeAt(claim, index) == Config.Cells.Cabin then
				expectRejected(MiningService.checkHit(player, claim.slot, index, now), "a Supply Cabin block")
				break
			end
		end

		-- Pretend a hit was just accepted, try again at the same moment, then undo.
		local saved = lastAcceptedHit[player]
		lastAcceptedHit[player] = now
		local ok = MiningService.checkHit(player, claim.slot, face[2], now)
		lastAcceptedHit[player] = saved
		expectRejected(ok, "a second hit at the same moment")
	end)

	SelfCheck.add("mining accepts the nearest face block", function(player)
		local claim = ClaimService.getClaimOf(player)
		assert(claim, "player has no claim")
		local face = faceBlocksByDistance(player, claim)
		local ok, reason = MiningService.checkHit(player, claim.slot, face[1], os.clock() + 10)
		assert(ok, `rejected: {reason}`)
	end)
end

function MiningService.start()
	Remotes.get("MineHit").OnServerEvent:Connect(function(player: Player, slot: any, index: any)
		local now = os.clock()
		if not MiningService.checkHit(player, slot, index, now) then
			return
		end
		lastAcceptedHit[player] = now
		applyHit(player, slot, index)
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastAcceptedHit[player] = nil
	end)

	registerChecks()
end

return MiningService
