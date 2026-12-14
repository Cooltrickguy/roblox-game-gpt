--!strict
-- Runs every test spec with Lune:  lune run tests/run
--
-- Each spec file returns a table of  ["test name"] = function() ... end.
-- Add one line to `specs` per spec file (no dynamic requires, on purpose:
-- it keeps the list explicit and easy to read).

local process = require("@lune/process")

local specs: { { any } } = {
	{ "config", require("./config.spec") },
	{ "minedcodec", require("./minedcodec.spec") },
	{ "grid", require("./grid.spec") },
	{ "worldgen", require("./worldgen.spec") },
	{ "mining", require("./mining.spec") },
	{ "pack", require("./pack.spec") },
	{ "warmth", require("./warmth.spec") },
	{ "forge", require("./forge.spec") },
	{ "looptext", require("./looptext.spec") },
	{ "upgrades", require("./upgrades.spec") },
	{ "heaters", require("./heaters.spec") },
	{ "explore", require("./explore.spec") },
}

local failed = 0
local passed = 0

for _, entry in specs do
	local specName: string = entry[1]
	local tests: { [string]: () -> () } = entry[2]

	-- Sort test names so the output order is stable between runs.
	local names = {}
	for name in tests do
		table.insert(names, name)
	end
	table.sort(names)

	for _, testName in names do
		local ok, err = pcall(tests[testName])
		if ok then
			passed += 1
			print(`PASS {specName} › {testName}`)
		else
			failed += 1
			print(`FAIL {specName} › {testName}\n     {err}`)
		end
	end
end

if failed == 0 then
	print(`All tests passed ({passed})`)
	process.exit(0)
else
	print(`{failed} test(s) failed, {passed} passed`)
	process.exit(1)
end
