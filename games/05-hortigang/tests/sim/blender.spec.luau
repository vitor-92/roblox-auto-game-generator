-- Port of packages/sim/src/blender.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local blender = S.KITS["blender-bot"]
	local slash = H.asMelee(blender.attack)
	local spin = H.asSpin(blender.super)

	describe("blender bot slash", function()
		it("hits every enemy in the frontal arc", function()
			local world = S.createWorld()
			local b = S.spawnHero(world, "blender-bot", "blue", { x = 0, y = 0 })
			local front = S.spawnHero(world, "carrot-sniper", "red", { x = 2, y = 0 })
			local diagonal = S.spawnHero(world, "carrot-sniper", "red", { x = 1.3, y = 1.3 })
			local behind = S.spawnHero(world, "carrot-sniper", "red", { x = -2, y = 0 })
			S.setHeroInput(world, b.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			expect(front.hp).toBe(front.maxHp - slash.damage)
			expect(diagonal.hp).toBe(diagonal.maxHp - slash.damage)
			expect(behind.hp).toBe(behind.maxHp)
		end)
	end)

	describe("blender bot super (blend mode)", function()
		local function startSpin()
			local world = S.createWorld()
			local b = S.spawnHero(world, "blender-bot", "blue", { x = 0, y = 0 })
			b.superCharge = 1
			S.setHeroInput(world, b.id, { super = true })
			run(world, 1)
			S.setHeroInput(world, b.id, {})
			return world, b
		end

		it("damages nearby enemies over its whole duration", function()
			local world, b = startSpin()
			local victim = S.spawnHero(world, "broccoli-tank", "red", { x = 1.8, y = 0 })
			run(world, S.round(spin.seconds * TICK_RATE))
			local dealt = victim.maxHp - victim.hp
			expect(dealt).toBeGreaterThan(spin.damagePerSecond * spin.seconds * 0.8)
			expect(b.spinTicks).toBe(0)
		end)

		it("drags nearby enemies inward", function()
			local world = startSpin()
			local victim = S.spawnHero(world, "broccoli-tank", "red", { x = 2.8, y = 0 })
			run(world, TICK_RATE)
			expect(victim.pos.x).toBeLessThan(2.6)
		end)

		it("leaves the robot dizzy with inverted controls afterwards", function()
			local world, b = startSpin()
			run(world, S.round(spin.seconds * TICK_RATE))
			expect(b.dizzyTicks).toBeGreaterThan(0)
			local x = b.pos.x
			S.setHeroInput(world, b.id, { move = { x = 1, y = 0 } })
			run(world, 5)
			expect(b.pos.x).toBeLessThan(x)

			run(world, S.round(spin.dizzySeconds * TICK_RATE))
			local x2 = b.pos.x
			run(world, 5)
			expect(b.pos.x).toBeGreaterThan(x2)
		end)

		it("cannot attack while spinning", function()
			local world, b = startSpin()
			S.setHeroInput(world, b.id, { attack = true })
			local fires = S.filter(run(world, TICK_RATE), function(e)
				return e.type == "fire"
			end)
			expect(fires).toHaveLength(0)
		end)
	end)
end
