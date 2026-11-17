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

	return H
end
