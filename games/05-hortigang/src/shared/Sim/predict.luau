--!nocheck
-- Port of packages/sim/src/predict.ts
-- Client-side prediction of the local player's movement. Online, the client
-- renders its own hero where it *will* be once the server applies the inputs it
-- has not acknowledged yet, so moving feels instant despite the latency.
--
-- Uses the same movement code as the simulation (on a copy of the hero; the
-- world is only read). Dashes and pulls are not predicted: they can hit and
-- explode, which only the server decides.
return function(S)
	-- Where `hero` ends up after one tick per move in `moves` ({ pos, facing }), or nil when it cannot be predicted.
	function S.predictMovement(world, hero, moves)
		if not hero.alive or hero.dash or hero.pull then
			return nil
		end
		local ghost = table.clone(hero)
		ghost.pos = S.vec2(hero.pos.x, hero.pos.y)
		ghost.vel = S.vec2()
		ghost.input = S.emptyInput()
		for _, move in moves do
			local input = S.emptyInput()
			input.move = S.clampLength(move, 1)
			ghost.input = input
			S.updateHeroMovement(world, ghost)
			if ghost.form == "normal" then
				S.resolveObstacles(world.obstacles, ghost.pos, ghost.radius)
			end
			S.clampToArena(world.arena, ghost)
		end
		return { pos = ghost.pos, facing = ghost.facing }
	end

	-- The projectiles `hero` would fire right now with `input` (basic attack only), for drawing the
	-- player's own shot before the server confirms it. Runs the real firing code on a throwaway copy:
	-- `world` is only read. Ammo and cooldown are not checked (the caller tracks them, since the hero
	-- it has is from an older snapshot). Ids count up from `firstId`, which should be negative so they
	-- never clash with the server's. Empty when the attack is not a projectile or the hero is busy.
	function S.predictShot(world, hero, input, firstId)
		if S.KITS[hero.character].attack.type ~= "projectile" or not input.attack or input.super then
			return {}
		end
		local scratch = table.clone(world)
		scratch.projectiles = {}
		scratch.events = {}
		scratch.nextId = firstId
		local ghost = table.clone(hero)
		ghost.pos = S.vec2(hero.pos.x, hero.pos.y)
		ghost.vel = S.vec2()
		local ghostInput = table.clone(input)
		ghostInput.move = S.vec2(input.move.x, input.move.y)
		ghostInput.aim = S.vec2(input.aim.x, input.aim.y)
		ghost.input = ghostInput
		ghost.ammo = 1
		ghost.attackCooldownTicks = 0
		-- No overheat in a prediction: it would explode on the real heroes.
		ghost.heat = 0
		S.handleAttacks(scratch, ghost)
		return scratch.projectiles
	end

	-- Moves predicted projectiles `ticks` sim ticks, visual only: they stop at the end of their range,
	-- at walls and obstacles, and (straight shots) on the first enemy in the way. Returns the ones still
	-- flying; never changes `world`.
	function S.advancePredictedShots(world, shots, ticks)
		local flying = {}
		for _, shot in shots do
			local p = table.clone(shot)
			p.pos = S.vec2(shot.pos.x, shot.pos.y)
			local alive = true
			local i = 0
			while i < ticks and alive do
				-- JS `Math.hypot(...) || 1`: a zero (or NaN) speed counts as 1.
				local speed = S.hypot(p.vel.x, p.vel.y)
				if speed == 0 or speed ~= speed then
					speed = 1
				end
				local stepLen = math.min(speed * S.DT, p.range - p.traveled)
				local to = S.vec2(p.pos.x + (p.vel.x / speed) * stepLen, p.pos.y + (p.vel.y / speed) * stepLen)
				if not p.lob then
					local hit = false
					for _, h in world.heroes do
						if
							S.isTargetable(h)
							and h.side ~= p.side
							and S.segmentCircleHit(p.pos, to, h.pos, h.radius + p.radius) ~= nil
						then
							hit = true
							break
						end
					end
					local outside = math.abs(to.x) > world.arena.width / 2 - p.radius
						or math.abs(to.y) > world.arena.height / 2 - p.radius
					if hit or outside or S.obstacleAt(world.obstacles, to, p.radius) then
						alive = false
					end
				end
				p.pos = to
				p.traveled += stepLen
				if p.traveled >= p.range - 1e-9 then
					alive = false
				end
				i += 1
			end
			if alive then
				table.insert(flying, p)
			end
		end
		return flying
	end
end
