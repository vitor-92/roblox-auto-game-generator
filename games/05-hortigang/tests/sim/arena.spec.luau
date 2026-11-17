-- arena.ts has no test file upstream; these checks pin the ported map data and collision helpers.
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("arena layouts", function()
		it("mirrors obstacles and bushes to the red half, in source order", function()
			local horta = S.HORTA_ARENA
			expect(horta.obstacles).toHaveLength(10)
			expect(horta.bushes).toHaveLength(8)
			expect(horta.obstacles[3]).toEqual({ kind = "crate", x = 0, y = 11, w = 4, h = 1.2 })
			expect(horta.obstacles[8]).toMatchObject({ kind = "crate", y = -11, w = 4, h = 1.2 })
			expect(horta.bushes[5].pos).toEqual({ x = 9, y = -10 })
			expect(S.COLINA_ARENA.spawns).toBe(horta.spawns)
			expect(S.BATATAL_ARENA.spawns).toBe(horta.spawns)
		end)

		it("has every layout keyed by its id", function()
			for _, id in S.LAYOUT_IDS do
				expect(S.LAYOUTS[id].id).toBe(id)
			end
			expect(S.CAMPINHO_ARENA.bushes).toHaveLength(2)
			expect(S.SALADEIRA_ARENA.bushes).toHaveLength(3)
			expect(S.SALADEIRA_ARENA.bushes[1].pos).toEqual({ x = 0, y = 0 })
			expect(S.COLHEITA_ARENA.obstacles).toHaveLength(12)
			expect(S.COLHEITA_ARENA.harvest.lanes[2][1]).toEqual({ x = 3.5, y = 20 })
		end)

		it("places the Saladeira spawns on the ring, rounded to hundredths", function()
			local spawns = S.SALADEIRA_ARENA.spawns
			expect(spawns.blue[1]).toEqual({ x = 0, y = 12.5 })
			expect(spawns.blue[2]).toEqual({ x = -8.23, y = -6.25 })
			expect(spawns.blue[3]).toEqual({ x = 8.23, y = -6.25 })
			expect(spawns.red[1]).toEqual({ x = 0, y = -12.5 })
			expect(spawns.red[2]).toEqual({ x = 8.23, y = 6.25 })
			expect(spawns.red[3]).toEqual({ x = -8.23, y = 6.25 })
		end)
	end)

	describe("collision helpers", function()
		local box = { kind = "crate", x = 0, y = 0, w = 2, h = 2 }

		it("finds obstacles and bushes at a point", function()
			expect(S.insideObstacle(box, { x = 1, y = 1 })).toBe(true)
			expect(S.insideObstacle(box, { x = 1.2, y = 0 })).toBe(false)
			expect(S.insideObstacle(box, { x = 1.2, y = 0 }, 0.3)).toBe(true)
			expect(S.obstacleAt({ box }, { x = 0.5, y = 0 })).toBe(box)
			expect(S.obstacleAt({ box }, { x = 3, y = 0 })).toBeNil()
			local bush = { pos = { x = 5, y = 5 }, radius = 1 }
			expect(S.bushAt({ bush }, { x = 5.5, y = 5 })).toBe(bush)
			expect(S.bushAt({ bush }, { x = 7, y = 5 })).toBeNil()
		end)

		it("pushes a circle out of a box edge and reports the blocked axis", function()
			local pos = { x = 1.3, y = 0 }
			local blocked = S.resolveObstacles({ box }, pos, 0.5)
			expect(pos.x).toBeCloseTo(1.5, 9)
			expect(pos.y).toBe(0)
			expect(blocked).toEqual({ x = true, y = false })
		end)

		it("leaves along the shallowest axis when the center is inside", function()
			local pos = { x = 0, y = 0.8 }
			local blocked = S.resolveObstacles({ box }, pos, 0.5)
			expect(pos.y).toBeCloseTo(1.5, 9)
			expect(blocked).toEqual({ x = false, y = true })
			local centered = { x = 0, y = 0 }
			S.resolveObstacles({ { kind = "hay", x = 0, y = 0, w = 1, h = 4 } }, centered, 0.5)
			expect(centered.x).toBeCloseTo(1, 9)
		end)
	end)
end
