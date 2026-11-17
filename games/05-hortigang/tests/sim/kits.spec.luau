-- Port of packages/sim/src/kits.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("ability damage (character screen)", function()
		it("counts every projectile of a spread and the hit of melee attacks", function()
			local corn = S.abilityDamage(S.KITS["corn-popper"].attack)
			expect(corn.hits).toBeGreaterThan(1)
			expect(corn.total).toBe(corn.perHit * corn.hits)
			local blender = S.abilityDamage(S.KITS["blender-bot"].attack)
			expect(blender).toEqual({ perHit = blender.total, hits = 1, total = blender.total })
		end)

		it("every character deals damage with its attack and its super", function()
			for _, id in S.CHARACTER_IDS do
				expect(S.abilityDamage(S.KITS[id].attack).total).toBeGreaterThan(0)
				expect(S.abilityDamage(S.KITS[id].super).total).toBeGreaterThanOrEqual(0)
			end
		end)
	end)
end
