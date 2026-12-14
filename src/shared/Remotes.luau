--!strict
-- The one place RemoteEvents are made and found.
--
-- Server: Remotes.get(name) creates ReplicatedStorage.Remotes.<name> if missing.
-- Client: Remotes.get(name) waits for the server to have made it.
--
-- What each remote carries (server is always the authority):
--   MineHit      client → server  (slot: number, index: number)
--   BlockBroken  server → clients (position: Vector3, cellType: number, collected: boolean, miner: Player)
--   SoldOre      server → client  (Pack.SellSummary: { total, lines = { { oreId, count, price, subtotal } } })
--                only when bars were sold; otherwise a Notify explains why not
--   Notify       server → client  (text: string, kind: "good" | "warn" | "info")
--   OpenWorkbench server → client (the owner used their Workbench's prompt)
--   BuyUpgrade   client → server  (track: string)
--   ChooseFork   client → server  (track: string, forkId: string)
--   PlaceHeater  client → server  ()   places a heater in the cell the player stands in
--   OreSense     server → client  ({ { position: Vector3, cellType: number } })  hidden ore nearby
--   BlackedOut   server → client  (lost: { [oreName]: number })
--   DevAction    client → server  (action: string)   Studio only

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.Names = {
	"MineHit",
	"BlockBroken",
	"SoldOre",
	"Notify",
	"BlackedOut",
	"DevAction",
	"OpenWorkbench",
	"BuyUpgrade",
	"ChooseFork",
	"PlaceHeater",
	"OreSense",
	"SetGoal",
}

local known: { [string]: boolean } = {}
for _, name in Remotes.Names do
	known[name] = true
end

local FOLDER_NAME = "Remotes"

function Remotes.get(name: string): RemoteEvent
	assert(known[name], `Unknown remote "{name}"`)

	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end
		local remote = folder:FindFirstChild(name)
		if not remote then
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		return remote :: RemoteEvent
	end

	return ReplicatedStorage:WaitForChild(FOLDER_NAME):WaitForChild(name) :: RemoteEvent
end

return Remotes
