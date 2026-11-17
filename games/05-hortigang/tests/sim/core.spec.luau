return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("rng (mulberry32)", function()
		it("matches the TypeScript sequence for seed 1", function()
			local want = { 0.6270739405881613, 0.002735721180215478, 0.5274470399599522, 0.9810509674716741, 0.9683778982143849 }
			local s = 1
			for i = 1, 5 do
				local r = S.nextRandom(s)
				expect(r.value).toBeCloseTo(want[i], 12)
				s = r.state
			end
		end)
		it("matches after 1000 draws from seed 123456", function()
			local s = 123456
			for _ = 1, 1000 do
				s = S.nextRandom(s).state
			end
			expect(s).toBe(1909868360)
			expect(S.nextRandom(s).value).toBeCloseTo(0.6180337069090456, 12)
		end)
	end)

	describe("js helpers", function()
		it("rounds like Math.round", function()
			expect(S.round(-2.5)).toBe(-2)
			expect(S.round(2.5)).toBe(3)
			expect(S.jsmod(-7, 3)).toBe(-1)
		end)
		it("clamps vector length", function()
			local v = S.clampLength({ x = 3, y = 4 }, 1)
			expect(v.x).toBeCloseTo(0.6)
			expect(S.length(v)).toBeCloseTo(1)
		end)
	end)
end
