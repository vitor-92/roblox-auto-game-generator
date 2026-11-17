-- Port of packages/sim/src/onion.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["onion-ninja"]
	local slash = H.asMelee(kit.attack)
	local vanish = H.asDash(kit.super)

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
	end
	local function targetIds(list)
		return S.map(list, function(h)
			return h.targetId
		end)
	end

	-- Uses the super toward +x, aiming `distance` away, and lets the dash finish.
	local function dash(world, onion, distance)
		onion.superCharge = 1
		S.setHeroInput(world, onion.id, { aim = { x = distance, y = 0 }, super = true })
		local events = run(world, 1)
		S.setHeroInput(world, onion.id, {})
		for _, e in run(world, math.ceil((distance / vanish.speed) * TICK_RATE) + 2) do
			table.insert(events, e)
		end
		return events
	end

	describe("Cebola Ninja", function()
		it("is the fastest of the roster and frail", function()
			local others = S.map(
				S.filter(S.CHARACTER_IDS, function(id)
					return id ~= "onion-ninja"
				end),
				function(id)
					return S.CHARACTERS[id]
				end
			)
			local maxSpeed = -math.huge
			for _, c in others do
				maxSpeed = math.max(maxSpeed, c.speed)
			end
			expect(S.CHARACTERS["onion-ninja"].speed).toBeGreaterThan(maxSpeed)
			expect(S.CHARACTERS["onion-ninja"].maxHp).toBeLessThan(S.CHARACTERS["broccoli-tank"].maxHp / 1.5)
		end)

		it("slashes whoever is in front, up close, and lunges into the cut", function()
			local world = S.createWorld()
			local onion = S.spawnHero(world, "onion-ninja", "blue", { x = 0, y = 0 })
			local front = S.spawnHero(world, "broccoli-tank", "red", { x = 1.6, y = 0 })
			local behind = S.spawnHero(world, "broccoli-tank", "red", { x = -1.6, y = 0 })
			local far = S.spawnHero(world, "broccoli-tank", "red", { x = 4, y = 0 })
			S.setHeroInput(world, onion.id, { aim = { x = 1, y = 0 }, attack = true })
			local events = run(world, 1)
			S.setHeroInput(world, onion.id, {})
			local struck = targetIds(hits(events))
			expect(struck).toEqual({ front.id })
			expect(front.hp).toBe(front.maxHp - slash.damage)
			expect(behind.hp).toBe(behind.maxHp)
			expect(far.hp).toBe(far.maxHp)
			run(world, 3)
			expect(onion.pos.x).toBeGreaterThan(0.3)
		end)

		it("the super cuts through everyone on the way without stopping", function()
			local world = S.createWorld()
			local onion = S.spawnHero(world, "onion-ninja", "blue", { x = -4, y = 0 })
			local first = S.spawnHero(world, "broccoli-tank", "red", { x = -2, y = 0.2 })
			local second = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = -0.2 })
			local aside = S.spawnHero(world, "broccoli-tank", "red", { x = -1, y = 4 })
			local events = dash(world, onion, vanish.distance)
			local struck = targetIds(S.filter(hits(events), function(h)
				return h.kind == "onion-vanish"
			end))
			table.sort(struck)
			local want = { first.id, second.id }
			table.sort(want)
			expect(struck).toEqual(want)
			expect(first.hp).toBe(first.maxHp - vanish.contactDamage)
			expect(aside.hp).toBe(aside.maxHp)
			-- Went the whole way, past both.
			expect(onion.dash).toBeNull()
			expect(onion.pos.x).toBeGreaterThan(second.pos.x + 1)
			expect(math.abs(onion.pos.x - (-4 + vanish.distance))).toBeLessThan(1)
			-- The super does not recharge itself.
			expect(onion.superCharge).toBe(0)
		end)

		it("the dash ends in a cloud of tears that slows enemies inside, not allies", function()
			local world = S.createWorld()
			local onion = S.spawnHero(world, "onion-ninja", "blue", { x = -4, y = 0 })
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 1, y = 1.5 })
			local outside = S.spawnHero(world, "carrot-sniper", "red", { x = 1, y = 6 })
			local ally = S.spawnHero(world, "carrot-sniper", "blue", { x = 1, y = -1.5 })
			dash(world, onion, 5)
			local zone = S.find(world.zones, function(z)
				return z.kind == "onion-tears"
			end)
			expect(zone).toBeDefined()
			expect(zone.pos.x).toBeCloseTo(onion.pos.x, 1)
			expect(zone.side).toBe(onion.side)
			expect(S.speedMultiplier(world, enemy)).toBeCloseTo(1 - vanish.endZone.slow)
			expect(S.speedMultiplier(world, outside)).toBe(1)
			expect(S.speedMultiplier(world, ally)).toBe(1)
			expect(S.speedMultiplier(world, onion)).toBe(1)
			-- Tears do not hurt.
			local hp = enemy.hp
			run(world, 2 * TICK_RATE)
			expect(enemy.hp).toBe(hp)
			-- And they dry up.
			run(world, S.round(vanish.endZone.durationSeconds * TICK_RATE))
			expect(world.zones).toHaveLength(0)
		end)

		it("comes out of the dash cloaked: enemies far away cannot see or target her", function()
			local world = S.createWorld()
			local onion = S.spawnHero(world, "onion-ninja", "blue", { x = -4, y = 0 })
			local far = S.spawnHero(world, "carrot-sniper", "red", { x = 1, y = S.REVEAL_DISTANCE + 2 })
			dash(world, onion, 5)
			expect(onion.cloakTicks).toBeGreaterThan(0)
			expect(S.isHiddenFrom(world, onion, far.side)).toBe(true)
			expect(S.isHiddenFrom(world, onion, onion.side)).toBe(false)
			expect(S.nearestEnemy(world, far)).toBeUndefined()

			-- Someone close by sees through it.
			local close = S.spawnHero(world, "carrot-sniper", "red", { x = onion.pos.x + 1.5, y = 0 })
			expect(S.isHiddenFrom(world, onion, close.side)).toBe(false)
			close.pos.y = 30
			expect(S.isHiddenFrom(world, onion, far.side)).toBe(true)

			-- The cloak wears off.
			run(world, S.round(vanish.cloakSeconds * TICK_RATE))
			expect(onion.cloakTicks).toBe(0)
			expect(S.isHiddenFrom(world, onion, far.side)).toBe(false)
		end)

		it("attacking or getting hit gives her away for a moment", function()
			local world = S.createWorld()
			local onion = S.spawnHero(world, "onion-ninja", "blue", { x = -4, y = 0 })
			local far = S.spawnHero(world, "carrot-sniper", "red", { x = 1, y = S.REVEAL_DISTANCE + 3 })
			dash(world, onion, 5)
			expect(S.isHiddenFrom(world, onion, far.side)).toBe(true)
			S.setHeroInput(world, onion.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, onion.id, {})
			expect(S.isHiddenFrom(world, onion, far.side)).toBe(false)
		end)
	end)
end
