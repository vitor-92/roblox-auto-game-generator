--!nocheck
-- Port of constants.ts, math.ts and rng.ts, plus small helpers that stand in for
-- JavaScript built-ins (Math.round, Array.find/filter/some, Math.imul...).
-- Every Sim module is `return function(S) ... end` and reads other modules
-- through the shared namespace `S` at call time (see Sim/init.luau).

return function(S)
	-- constants.ts --------------------------------------------------------
	S.TICK_RATE = 30
	S.DT = 1 / S.TICK_RATE
	S.RESPAWN_SECONDS = 5
	S.REGEN_DELAY_SECONDS = 3
	S.REGEN_PER_SECOND = 0.13
	S.KNOCKBACK_DAMPING = 0.8
	S.FACE_LOCK_SECONDS = 0.3

	S.INF = math.huge
	S.PI = math.pi

	-- math.ts -------------------------------------------------------------
	function S.vec2(x, y)
		return { x = x or 0, y = y or 0 }
	end

	function S.length(v)
		return math.sqrt(v.x * v.x + v.y * v.y)
	end

	function S.clampLength(v, max)
		local len = S.length(v)
		if len <= max or len == 0 then
			return { x = v.x, y = v.y }
		end
		local k = max / len
		return { x = v.x * k, y = v.y * k }
	end

	function S.clamp(value, min, max)
		return math.min(max, math.max(min, value))
	end

	function S.hypot(x, y)
		return math.sqrt(x * x + y * y)
	end

	-- JavaScript Math.round: halves round toward +infinity (-2.5 -> -2, 2.5 -> 3).
	function S.round(x)
		return math.floor(x + 0.5)
	end

	-- JavaScript Math.trunc / `x | 0` for values in int32 range.
	function S.trunc(x)
		if x >= 0 then
			return math.floor(x)
		end
		return math.ceil(x)
	end

	-- JavaScript `%`: result has the sign of the dividend.
	function S.jsmod(a, b)
		return math.fmod(a, b)
	end

	function S.sign(x)
		if x > 0 then
			return 1
		elseif x < 0 then
			return -1
		end
		return 0
	end

	-- rng.ts (mulberry32) -------------------------------------------------
	local U32 = 4294967296

	-- 32-bit multiply, like Math.imul, on unsigned 32-bit operands. Result is unsigned.
	local function imul(a, b)
		a = a % U32
		b = b % U32
		local aHi, aLo = math.floor(a / 65536), a % 65536
		local bHi, bLo = math.floor(b / 65536), b % 65536
		local mid = (aHi * bLo + aLo * bHi) % 65536
		return (mid * 65536 + aLo * bLo) % U32
	end
	S.imul = imul

	-- Same sequence as the TypeScript version. The state is kept as an unsigned
	-- 32-bit number (the TS one is the same bits read as signed).
	function S.nextRandom(state)
		local nextState = (state + 0x6d2b79f5) % U32
		local t = nextState
		t = imul(bit32.bxor(t, bit32.rshift(t, 15)), bit32.bor(t, 1))
		t = bit32.bxor(t, (t + imul(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(t, 61))) % U32)
		local value = bit32.bxor(t, bit32.rshift(t, 14)) / U32
		return { value = value, state = nextState }
	end

	-- Array helpers (1-based Luau arrays) ----------------------------------
	function S.find(list, pred)
		for _, v in list do
			if pred(v) then
				return v
			end
		end
		return nil
	end

	function S.findIndex(list, pred)
		for i, v in list do
			if pred(v) then
				return i
			end
		end
		return nil
	end

	function S.filter(list, pred)
		local out = {}
		for _, v in list do
			if pred(v) then
				table.insert(out, v)
			end
		end
		return out
	end

	function S.map(list, fn)
		local out = table.create(#list)
		for i, v in list do
			out[i] = fn(v, i)
		end
		return out
	end

	function S.some(list, pred)
		for _, v in list do
			if pred(v) then
				return true
			end
		end
		return false
	end

	function S.every(list, pred)
		for _, v in list do
			if not pred(v) then
				return false
			end
		end
		return true
	end

	function S.includes(list, value)
		return table.find(list, value) ~= nil
	end

	function S.sum(list, fn)
		local total = 0
		for _, v in list do
			total += if fn then fn(v) else v
		end
		return total
	end

	-- Removes, in place, every element that fails `pred` (keeps order).
	function S.retain(list, pred)
		local j = 0
		local n = #list
		for i = 1, n do
			local v = list[i]
			if pred(v) then
				j += 1
				list[j] = v
			end
		end
		for i = j + 1, n do
			list[i] = nil
		end
	end

	-- Shallow copy, like `{ ...obj }` / `[...arr]`.
	function S.copy(t)
		return table.clone(t)
	end

	function S.deepCopy(t)
		if type(t) ~= "table" then
			return t
		end
		local out = {}
		for k, v in t do
			out[k] = S.deepCopy(v)
		end
		return out
	end

	-- Sorted copy with a stable order (Array.prototype.sort is stable in JS; table.sort is not).
	function S.stableSort(list, less)
		local indexed = table.create(#list)
		for i, v in list do
			indexed[i] = { v = v, i = i }
		end
		table.sort(indexed, function(a, b)
			if less(a.v, b.v) then
				return true
			end
			if less(b.v, a.v) then
				return false
			end
			return a.i < b.i
		end)
		for i, e in indexed do
			list[i] = e.v
		end
		return list
	end

	-- Ordered keys of a record (JS object key order is insertion order; Luau has none,
	-- so records that must be iterated in order keep an explicit key list).
	function S.keys(t)
		local out = {}
		for k in t do
			table.insert(out, k)
		end
		table.sort(out)
		return out
	end
end
