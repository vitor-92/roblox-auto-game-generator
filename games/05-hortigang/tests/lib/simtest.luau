-- Port of packages/sim/src/test-utils.ts
return function(S)
	local H = {}

	local function expectType(ability, kind)
		if ability.type ~= kind then
			error("expected a " .. kind .. " ability, got " .. tostring(ability.type), 2)
		end
		return ability
	end

	function H.asProjectile(a)
		return expectType(a, "projectile")
	end
	function H.asMelee(a)
		return expectType(a, "melee")
	end
	function H.asDash(a)
		return expectType(a, "dash")
	end
	function H.asSpin(a)
		return expectType(a, "spin")
	end
	function H.asSummon(a)
		return expectType(a, "summon")
	end

	-- Steps the world and returns every event produced.
	function H.run(world, ticks)
		local events = {}
		for _ = 1, ticks do
			S.step(world)
			for _, e in world.events do
				table.insert(events, e)
			end
		end
		return events
	end

	-- Stand-in for JSON.stringify(world) in determinism checks: a dump with sorted keys and full float precision.
	local function dump(v, out)
		local kind = type(v)
		if kind == "number" then
			table.insert(out, string.format("%.17g", v))
		elseif kind == "string" then
			table.insert(out, string.format("%q", v))
		elseif kind == "table" then
			local keys = {}
			for k in v do
				table.insert(keys, k)
			end
			table.sort(keys, function(a, b)
				return tostring(a) < tostring(b)
			end)
			table.insert(out, "{")
			for _, k in keys do
				table.insert(out, tostring(k) .. "=")
				dump(v[k], out)
				table.insert(out, ",")
			end
			table.insert(out, "}")
		else
			table.insert(out, tostring(v))
		end
	end
	function H.stringify(v)
		local out = {}
		dump(v, out)
		return table.concat(out)
	end

	return H
end
