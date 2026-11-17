--!nocheck
-- Port of packages/sim/src/plow.ts
-- The giant tractor: plows the field from the edges inward. Heroes outside the
-- remaining circle take damage. Used by Salada Mista (the whole match) and by
-- Colheita (sudden death).
--
-- Salada Mista (design doc 6.3): free-for-all, no respawn, last one standing wins.
return function(S)
	S.SALAD_PLOW_DELAY_SECONDS = 5
	S.SALAD_PLOW_SECONDS = 100
	-- Damage per second outside the circle while it shrinks, and once it is done.
	S.PLOW_DAMAGE_PER_SECOND = 500
	S.PLOW_DAMAGE_FINAL_PER_SECOND = 1000
	-- Damage is applied in pulses this many ticks apart.
	local PLOW_PULSE_TICKS = 10

	function S.createPlow(center, startRadius, endRadius, delaySeconds, shrinkSeconds)
		return {
			center = S.vec2(center.x, center.y),
			radius = startRadius,
			startRadius = startRadius,
			endRadius = endRadius,
			delayTicks = S.round(delaySeconds * S.TICK_RATE),
			shrinkTicks = S.round(shrinkSeconds * S.TICK_RATE),
			elapsed = 0,
		}
	end

	function S.outsidePlow(plow, hero)
		return S.hypot(hero.pos.x - plow.center.x, hero.pos.y - plow.center.y) > plow.radius
	end

	-- Shrinks the circle and damages heroes left outside (units are spared).
	function S.advancePlow(world, plow)
		plow.elapsed += 1
		local t = math.min(1, math.max(0, (plow.elapsed - plow.delayTicks) / plow.shrinkTicks))
		plow.radius = plow.startRadius + (plow.endRadius - plow.startRadius) * t
		if plow.elapsed % PLOW_PULSE_TICKS ~= 0 or plow.elapsed < plow.delayTicks then
			return
		end
		local perSecond = if t >= 1 then S.PLOW_DAMAGE_FINAL_PER_SECOND else S.PLOW_DAMAGE_PER_SECOND
		local damage = S.round((perSecond * PLOW_PULSE_TICKS) / S.TICK_RATE)
		for _, hero in world.heroes do
			if not hero.alive or S.isUnit(hero.character) or not S.outsidePlow(plow, hero) then
				continue
			end
			S.dealDamage(world, hero, damage, 0, false, "tractor-plow")
		end
	end

	function S.updateSalad(world, salad)
		S.advancePlow(world, salad.plow)
		local standing = S.filter(world.heroes, function(h)
			return h.alive and not S.isUnit(h.character)
		end)
		salad.alive = #standing
		if not world.match or world.match.phase == "ended" or #world.heroes < 2 then
			return
		end
		if #standing == 1 then
			S.endMatch(world, standing[1].team, standing[1].id)
		elseif #standing == 0 then
			S.endMatch(world, "draw", nil)
		end
	end
end
