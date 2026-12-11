--!strict
-- Tiny assertion helpers for the Lune test runner.
-- Each helper raises an error that names what was being checked and both values,
-- so a failing test explains itself in the runner's output.

local expect = {}

local function describe(value: any): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

function expect.equal(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {describe(expected)}, got {describe(actual)}`, 2)
	end
end

function expect.truthy(value: any, label: string?)
	if not value then
		error(`{label or "value"}: expected something truthy, got {describe(value)}`, 2)
	end
end

function expect.near(actual: number, expected: number, eps: number, label: string?)
	if math.abs(actual - expected) > eps then
		error(`{label or "value"}: expected {expected} ± {eps}, got {actual}`, 2)
	end
end

function expect.between(value: number, lo: number, hi: number, label: string?)
	if value < lo or value > hi then
		error(`{label or "value"}: expected between {lo} and {hi}, got {value}`, 2)
	end
end

return expect
