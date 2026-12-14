--!strict
-- Hearthfront server entry point. Starts each service, in this order.
-- Each commented line is switched on by the build-plan task named beside it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Server = script.Parent -- services are required from here as they switch on

-- Make every remote up front so clients never wait for one.
for _, name in Remotes.Names do
	Remotes.get(name)
end

require(Server.Services.DataService).start()                 -- T2
require(Server.World.TownBuilder).build(Config)              -- T8
require(Server.Services.ClaimService).start()                -- T9
require(Server.Services.UpgradeService).start()              -- Phase 2 (the Workbench)
require(Server.Services.EconomyService).start()              -- T10
require(Server.Services.HeaterService).start()               -- Phase 2 (heaters)
require(Server.Services.MiningService).start()               -- T10
require(Server.Services.ForgeService).start()                -- Phase 1 (the Forge)
require(Server.Services.OreSenseService).start()             -- Phase 2 (Ore Sense fork)
require(Server.Services.ExploreService).start()              -- Phase 6 (Supply Cabin, depth rewards)
require(Server.Dev.DevService).start()                       -- T11 (Studio only)
require(Server.Services.WarmthService).start()               -- T12
require(Server.Dev.SelfCheck).start()                        -- T8 (runs last, Studio only)

print("[Hearthfront] server started")
