--!strict
-- Studio-only self-test. Other modules register checks; when you press Play in
-- Studio, the server runs them all and prints a report to the Output window:
--
--   [SelfCheck] PASS <name>
--   [SelfCheck] FAIL <name>: <error>
--   [SelfCheck] N/M passed
--
-- A check fails by raising an error. Outside Studio nothing runs.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

type Check = { name: string, fn: (Player) -> () }

local SelfCheck = {}

local checks: { Check } = {}
local readyCondition: ((Player) -> boolean)? = nil

local READY_TIMEOUT_SECONDS = 30

function SelfCheck.add(name: string, fn: (player: Player) -> ())
	table.insert(checks, { name = name, fn = fn })
end

-- Checks wait for the first player, then until this returns true for them
-- (for example, "has a claim"). Without it, the player joining is enough.
function SelfCheck.setReadyCondition(condition: (Player) -> boolean)
	readyCondition = condition
end

local function run(player: Player)
	local passed = 0
	for _, check in checks do
		local ok, err = pcall(check.fn, player)
		if ok then
			passed += 1
			print(`[SelfCheck] PASS {check.name}`)
		else
			warn(`[SelfCheck] FAIL {check.name}: {err}`)
		end
	end
	print(`[SelfCheck] {passed}/{#checks} passed`)
end

function SelfCheck.start()
	if not RunService:IsStudio() then
		return
	end
	task.spawn(function()
		local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
		local condition = readyCondition
		if condition then
			local waited = 0
			while not condition(player) do
				if waited >= READY_TIMEOUT_SECONDS or player.Parent ~= Players then
					warn(`[SelfCheck] Gave up waiting for {player.Name} to be ready; running checks anyway`)
					break
				end
				waited += task.wait(0.25)
			end
		end
		run(player)
	end)
end

return SelfCheck
