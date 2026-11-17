-- Tiny vitest-like harness for Lune: describe / it / expect.
-- Specs are `return function(t) local describe, it, expect = t.describe, t.it, t.expect ... end`.

local T = {}

local results = { passed = 0, failed = 0, failures = {} }
local prefix = {}
local currentFile = ""

local function fmt(v, depth)
	depth = depth or 0
	if type(v) == "string" then
		return string.format("%q", v)
	end
	if type(v) ~= "table" then
		return tostring(v)
	end
	if depth > 2 then
		return "{...}"
	end
	local parts = {}
	local n = 0
	for k, val in v do
		n += 1
		if n > 12 then
			table.insert(parts, "...")
			break
		end
		table.insert(parts, tostring(k) .. "=" .. fmt(val, depth + 1))
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

local function deepEqual(a, b)
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in a do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function matches(actual, expected)
	if type(expected) ~= "table" then
		return actual == expected
	end
	if type(actual) ~= "table" then
		return false
	end
	for k, v in expected do
		if not matches(actual[k], v) then
			return false
		end
	end
	return true
end

local function fail(msg)
	error(msg, 3)
end

function T.expect(actual)
	local function make(negate)
		local m = {}
		local function check(ok, msg)
			if negate then
				ok = not ok
				msg = "not " .. msg
			end
			if not ok then
				error("expected " .. fmt(actual) .. " " .. msg, 3)
			end
		end
		function m.toBe(expected)
			check(actual == expected, "to be " .. fmt(expected))
		end
		function m.toEqual(expected)
			check(deepEqual(actual, expected), "to equal " .. fmt(expected))
		end
		function m.toMatchObject(expected)
			check(matches(actual, expected), "to match " .. fmt(expected))
		end
		function m.toBeCloseTo(expected, digits)
			digits = digits or 2
			local ok = type(actual) == "number" and math.abs(actual - expected) < (10 ^ -digits) / 2
			check(ok, "to be close to " .. tostring(expected) .. " (" .. digits .. " digits)")
		end
		function m.toBeGreaterThan(n)
			check(actual > n, "to be > " .. tostring(n))
		end
		function m.toBeGreaterThanOrEqual(n)
			check(actual >= n, "to be >= " .. tostring(n))
		end
		function m.toBeLessThan(n)
			check(actual < n, "to be < " .. tostring(n))
		end
		function m.toBeLessThanOrEqual(n)
			check(actual <= n, "to be <= " .. tostring(n))
		end
		-- JS null and undefined are both nil here.
		function m.toBeNil()
			check(actual == nil, "to be nil")
		end
		m.toBeNull = m.toBeNil
		m.toBeUndefined = m.toBeNil
		function m.toBeDefined()
			check(actual ~= nil, "to be defined")
		end
		function m.toBeTruthy()
			check(actual ~= nil and actual ~= false, "to be truthy")
		end
		function m.toBeFalsy()
			check(actual == nil or actual == false, "to be falsy")
		end
		function m.toHaveLength(n)
			local len = if type(actual) == "string" then #actual else #actual
			check(len == n, "to have length " .. n .. " (has " .. len .. ")")
		end
		function m.toContain(value)
			local found = false
			if type(actual) == "string" then
				found = string.find(actual, value, 1, true) ~= nil
			else
				for _, v in actual do
					if v == value then
						found = true
						break
					end
				end
			end
			check(found, "to contain " .. fmt(value))
		end
		function m.toThrow()
			local ok = pcall(actual)
			check(not ok, "to throw")
		end
		return m
	end
	local m = make(false)
	m["not"] = make(true)
	return m
end

function T.describe(name, body)
	table.insert(prefix, name)
	body()
	table.remove(prefix)
end

function T.it(name, body)
	local full = table.concat(prefix, " > ") .. " > " .. name
	local ok, err = xpcall(body, function(e)
		return tostring(e) .. "\n" .. debug.traceback(nil, 2)
	end)
	if ok then
		results.passed += 1
	else
		results.failed += 1
		table.insert(results.failures, currentFile .. ": " .. full .. "\n    " .. tostring(err))
	end
end
T.test = T.it

-- Stand-in for vitest's `it.each`-free style: skip a test without failing.
function T.skip(_name, _body) end

function T.setFile(name)
	currentFile = name
end

T.results = results
T.fail = fail

return T
