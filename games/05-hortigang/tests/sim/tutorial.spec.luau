-- Port of packages/sim/src/tutorial.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	-- Steps the tutorial with this input until `untilFn` is true (or the tick cap).
	local function play(world, state, input, untilFn, maxTicks)
		maxTicks = maxTicks or 20 * S.TICK_RATE
		local i = 0
		while i < maxTicks and not untilFn() do
			S.setHeroInput(world, state.playerId, input)
			S.step(world)
			S.advanceTutorial(world, state)
			i += 1
		end
		S.setHeroInput(world, state.playerId, {})
	end

	local function never()
		return false
	end

	local function heroById(world, id)
		return S.find(world.heroes, function(h)
			return h.id == id
		end)
	end

	describe("tutorial", function()
		it("starts with the player facing a dummy that does nothing, and no match", function()
			local tut = S.createTutorial("carrot-sniper")
			local world, state = tut.world, tut.state
			expect(world.match).toBeNull()
			expect(world.heroes).toHaveLength(2)
			expect(state.step).toBe("move")
			local dummy = heroById(world, state.dummyId)
			local before = table.clone(dummy.pos)
			for _ = 1, 3 * S.TICK_RATE do
				S.step(world)
				S.advanceTutorial(world, state)
			end
			expect(dummy.pos).toEqual(before)
			expect(state.step).toBe("move")
		end)

		it("goes through every lesson when the player does what each one asks", function()
			local tut = S.createTutorial("carrot-sniper")
			local world, state = tut.world, tut.state
			local player = heroById(world, state.playerId)
			local dummy = heroById(world, state.dummyId)
			local function toDummy()
				return { x = dummy.pos.x - player.pos.x, y = dummy.pos.y - player.pos.y }
			end
			local seen = { state.step }
			local function note()
				if seen[#seen] ~= state.step then
					table.insert(seen, state.step)
				end
			end

			-- 1. Walk.
			play(world, state, { move = { x = -1, y = 0 } }, function()
				return state.step ~= "move"
			end)
			note()
			expect(state.walked).toBeGreaterThanOrEqual(S.TUTORIAL_WALK)

			-- 2. Hit the dummy a few times: it loses life but never falls.
			play(world, state, {}, never, 1)
			local i = 0
			while i < 400 and state.step == "attack" do
				play(world, state, { aim = toDummy(), attack = true }, function()
					return state.step ~= "attack"
				end, 1)
				i += 1
			end
			note()
			expect(state.hits).toBeGreaterThanOrEqual(S.TUTORIAL_HITS)
			expect(dummy.alive).toBe(true)
			expect(dummy.hp).toBeGreaterThanOrEqual(dummy.maxHp * 0.5)

			-- 3. The super comes charged; using it ends the lesson.
			play(world, state, {}, never, 2)
			expect(player.superCharge).toBe(1)
			i = 0
			while i < 200 and state.step == "super" do
				play(world, state, { aim = toDummy(), super = true }, function()
					return state.step ~= "super"
				end, 1)
				i += 1
			end
			note()

			-- 4. Into a bush.
			local bush = world.bushes[1]
			for k = 2, #world.bushes do
				local b = world.bushes[k]
				if S.hypot(b.pos.x - player.pos.x, b.pos.y - player.pos.y) < S.hypot(bush.pos.x - player.pos.x, bush.pos.y - player.pos.y) then
					bush = b
				end
			end
			i = 0
			while i < 600 and state.step == "hide" do
				play(world, state, { move = { x = bush.pos.x - player.pos.x, y = bush.pos.y - player.pos.y } }, function()
					return state.step ~= "hide"
				end, 1)
				i += 1
			end
			note()
			expect(S.inCover(world, player)).toBe(true)
			-- The dummy is now a few hits from falling.
			expect(dummy.hp).toBeLessThanOrEqual(1200)

			-- 5. Knock it out.
			-- (walking back toward it: the bush may be out of range)
			i = 0
			while i < 900 and state.step == "knockout" do
				play(world, state, { move = toDummy(), aim = toDummy(), attack = true }, function()
					return state.step ~= "knockout"
				end, 1)
				i += 1
			end
			note()
			expect(seen).toEqual(table.clone(S.TUTORIAL_STEPS))
			-- The player never lost life for good.
			expect(player.hp).toBe(player.maxHp)
		end)

		it("hiding means a real bush: a cloak or a forest of one's own does not count", function()
			local tut = S.createTutorial("onion-ninja")
			local world, state = tut.world, tut.state
			local player = heroById(world, state.playerId)
			state.step = "hide"
			player.cloakTicks = 90
			expect(S.inCover(world, player)).toBe(true)
			play(world, state, {}, never, 5)
			expect(state.step).toBe("hide")
			local bush = world.bushes[1]
			player.pos = { x = bush.pos.x, y = bush.pos.y }
			play(world, state, {}, never, 1)
			expect(state.step).toBe("knockout")
		end)

		it("in the last lesson the dummy stays a few hits from falling, however long the player takes", function()
			local tut = S.createTutorial("carrot-sniper")
			local world, state = tut.world, tut.state
			local dummy = heroById(world, state.dummyId)
			state.step = "knockout"
			play(world, state, {}, never, 12 * S.TICK_RATE)
			expect(dummy.hp).toBeLessThanOrEqual(1200)
			expect(state.step).toBe("knockout")
		end)

		it("a lesson only moves on for its own deed", function()
			local tut = S.createTutorial("tomato-kamikaze")
			local world, state = tut.world, tut.state
			-- Attacking the air during the walking lesson does not skip ahead.
			play(world, state, { aim = { x = 1, y = 0 }, attack = true }, never, S.TICK_RATE)
			expect(state.step).toBe("move")
			expect(state.hits).toBe(0)
		end)
	end)
end
