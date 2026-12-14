--!strict
-- Hearthfront client entry point. Starts each controller, in this order.
-- Each commented line is switched on by the build-plan task named beside it.

local Client = script.Parent -- controllers are required from here as they switch on

require(Client.Controllers.MiningController).start()         -- T10
require(Client.Controllers.EffectsController).start()        -- T10
require(Client.Controllers.HudController).start()            -- T11
require(Client.Controllers.WorkbenchController).start()      -- Phase 2 (the Workbench)
require(Client.Controllers.MoodController).start()           -- Phase 3 (cold and warm mood)
require(Client.Controllers.HubController).start()            -- Phase 5 (the hub: prompts, way back to camp)
require(Client.Controllers.DevPanel).start()                 -- T11 (Studio only)

print("[Hearthfront] client started")
