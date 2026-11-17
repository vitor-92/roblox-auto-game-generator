--!nocheck
-- Port of packages/sim/src/tutorial.ts
-- The one-minute tutorial: a small guided practice on the Horta, against a training dummy that
-- never fights back. `createTutorial` sets the world up and `advanceTutorial`, called after every
-- `step`, moves from one lesson to the next when the player does what it asks.
--
-- There is no match and no clock: the player takes the time they need.
return function(S)
	S.TUTORIAL_STEPS = { "move", "attack", "super", "hide", "knockout", "done" }

	-- Distance to walk in the first lesson, in units.
	S.TUTORIAL_WALK = 5
	-- Hits on the dummy that finish the second lesson.
	S.TUTORIAL_HITS = 3
	-- The dummy never drops below this share of its life before the last lesson.
	local DUMMY_FLOOR = 0.5
	-- In the last lesson the dummy has this much life left at most: a few hits.
	local DUMMY_LAST_LIFE = 1200

	local PLAYER_START = S.vec2(2.5, 9.5)
	local DUMMY_START = S.vec2(2.5, 4.5)

	-- The world of the tutorial: the player with `character` and a dummy to practice on.
	-- Returns `{ world, state }`; state is `{ step, playerId, dummyId, walked, hits, last }`.
	function S.createTutorial(character, seed)
		seed = seed or 1
		local world = S.createWorld({ seed = seed, layout = S.HORTA_ARENA })
		local player = S.spawnHero(world, character, "blue", PLAYER_START)
		-- A broccoli: big, slow and with plenty of life to be hit.
		local dummy = S.spawnHero(world, "broccoli-tank", "red", DUMMY_START)
		-- Looking at each other.
		player.facing = -math.pi / 2
		dummy.facing = math.pi / 2
		return {
			world = world,
			state = {
				step = "move",
				playerId = player.id,
				dummyId = dummy.id,
				walked = 0,
				hits = 0,
				last = S.vec2(player.pos.x, player.pos.y),
			},
		}
	end

	-- Looks at what the last `step` did and moves the lesson on. Call it once after every `S.step(world)`.
	function S.advanceTutorial(world, state)
		local player = S.find(world.heroes, function(h)
			return h.id == state.playerId
		end)
		local dummy = S.find(world.heroes, function(h)
			return h.id == state.dummyId
		end)
		if not player or not dummy then
			return
		end

		-- The player cannot lose here, and the dummy only falls in the last lesson.
		if player.alive then
			player.hp = player.maxHp
		end
		if state.step ~= "knockout" and state.step ~= "done" and dummy.alive then
			dummy.hp = math.max(dummy.hp, dummy.maxHp * DUMMY_FLOOR)
		end

		local step = state.step
		if step == "move" then
			state.walked += S.hypot(player.pos.x - state.last.x, player.pos.y - state.last.y)
			if state.walked >= S.TUTORIAL_WALK then
				state.step = "attack"
			end
		elseif step == "attack" then
			state.hits += #S.filter(world.events, function(e)
				return e.type == "hit" and e.sourceId == player.id and e.targetId == dummy.id
			end)
			if state.hits >= S.TUTORIAL_HITS then
				state.step = "super"
			end
		elseif step == "super" then
			-- The super is handed over charged, and stays so until it is used.
			if
				S.some(world.events, function(e)
					return e.type == "fire" and e.heroId == player.id and e.ability == "super"
				end)
			then
				state.step = "hide"
			else
				player.superCharge = 1
			end
		elseif step == "hide" then
			-- A real bush: being cloaked or inside one's own broccoli forest also counts as cover, but is not the lesson.
			if S.bushAt(world.bushes, player.pos) then
				state.step = "knockout"
				if dummy.alive then
					dummy.hp = math.min(dummy.hp, DUMMY_LAST_LIFE)
				end
			end
		elseif step == "knockout" then
			if
				not dummy.alive
				or S.some(world.events, function(e)
					return e.type == "death" and e.heroId == dummy.id
				end)
			then
				state.step = "done"
			else
				-- "A few hits from falling", however long the player takes: its life does not grow back.
				dummy.hp = math.min(dummy.hp, DUMMY_LAST_LIFE)
			end
		end
		state.last = S.vec2(player.pos.x, player.pos.y)
	end
end
