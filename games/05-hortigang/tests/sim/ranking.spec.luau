-- Port of packages/sim/src/ranking.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	-- JS Date.UTC(year, monthIndex, day, hours, minutes) (month 0-based, may overflow into the next year).
	local function dateUTC(y, mi, d, h, min)
		y += mi // 12
		local m = mi % 12 + 1
		local yy = if m <= 2 then y - 1 else y
		local era = yy // 400
		local yoe = yy - era * 400
		local doy = (153 * ((m + 9) % 12) + 2) // 5 + (d or 1) - 1
		local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
		local days = era * 146097 + doe - 719468
		return ((days * 24 + (h or 0)) * 60 + (min or 0)) * 60000
	end

	local NOV = dateUTC(2026, 10, 13, 15, 30)

	local function with(profile, fields)
		local p = table.clone(profile)
		for k, v in fields do
			p[k] = v
		end
		return p
	end

	describe("ranked: tiers", function()
		it("names the tier and division of some points", function()
			expect(S.rankOf(0).name).toBe("Bronze III")
			expect(S.rankOf(150).name).toBe("Bronze II")
			expect(S.rankOf(299).name).toBe("Bronze I")
			expect(S.rankOf(300).name).toBe("Prata III")
			expect(S.rankOf(650).name).toBe("Ouro III")
			expect(S.rankOf(1199).name).toBe("Platina I")
			expect(S.rankOf(1400).name).toBe("Diamante I")
			expect(S.rankOf(1500).name).toBe("Mestre")
			expect(S.rankOf(9000).division).toBeNull()
		end)
	end)

	describe("ranked: bots", function()
		it("bots get harder with the rank: easy up to Prata, medium in Ouro and Platina, hard from Diamante", function()
			local function levels(list)
				return S.map(list, function(p)
					return S.rankedBotLevel(p)
				end)
			end
			expect(levels({ 0, 299, 300, 599 })).toEqual({ "easy", "easy", "easy", "easy" })
			expect(levels({ 600, 899, 900, 1199 })).toEqual({ "medium", "medium", "medium", "medium" })
			expect(levels({ 1200, 1499, 1500, 4000 })).toEqual({ "hard", "hard", "hard", "hard" })
		end)
	end)

	describe("ranked: points", function()
		it("a win against an even team gives 20, a loss takes 20", function()
			expect(S.pointsDelta(700, { outcome = "win", opponents = 700 })).toBe(20)
			expect(S.pointsDelta(700, { outcome = "loss", opponents = 700 })).toBe(-20)
			expect(S.pointsDelta(700, { outcome = "draw", opponents = 700 })).toBe(0)
		end)

		it("beating stronger players gives more, beating weaker ones less, within limits", function()
			local stronger = S.pointsDelta(700, { outcome = "win", opponents = 1000 })
			local weaker = S.pointsDelta(700, { outcome = "win", opponents = 400 })
			expect(stronger).toBeGreaterThan(20)
			expect(weaker).toBeLessThan(20)
			expect(S.pointsDelta(700, { outcome = "win", opponents = 5000 })).toBe(35)
			expect(S.pointsDelta(700, { outcome = "win", opponents = 0 })).toBe(10)
			expect(S.pointsDelta(700, { outcome = "loss", opponents = 5000 })).toBe(-8)
		end)

		it("Bronze loses half, nobody goes below zero, and only bots on the other side moves half", function()
			expect(S.pointsDelta(200, { outcome = "loss", opponents = 200 })).toBe(-10)
			expect(S.pointsDelta(5, { outcome = "loss", opponents = 5 })).toBe(-5)
			expect(S.pointsDelta(700, { outcome = "win", opponents = nil })).toBe(10)
			expect(S.pointsDelta(700, { outcome = "loss", opponents = nil })).toBe(-10)
		end)

		it("leaving is a loss, whatever the team did", function()
			expect(S.pointsDelta(700, { outcome = "win", opponents = 700, left = true })).toBe(-20)
		end)

		it("applies a match to the profile, counting wins, losses and the best of the season", function()
			local profile = S.newProfile("p")
			local first = S.applyRanked(profile, { outcome = "win", opponents = 0 }, NOV)
			expect(first.result).toEqual({ season = "2026-11", before = 0, after = 20, delta = 20, outcome = "win" })
			profile = first.profile
			profile = S.applyRanked(profile, { outcome = "loss", opponents = 0 }, NOV).profile
			expect(profile.ranked).toEqual({ season = "2026-11", points = 10, best = 20, wins = 1, losses = 1 })
		end)
	end)

	describe("ranked: seasons", function()
		it("a season is a calendar month", function()
			expect(S.seasonOf(NOV)).toBe("2026-11")
			expect(S.seasonOf(dateUTC(2026, 11, 31, 23, 59))).toBe("2026-12")
			expect(S.seasonName("2026-11")).toBe("Temporada de Novembro 2026")
			expect(S.msToSeasonEnd(dateUTC(2026, 10, 30, 23, 0))).toBe(3600000)
		end)

		it("a new season resets softly: above Ouro, half of what was above it", function()
			local last = { season = "2026-10", points = 1400, best = 1500, wins = 30, losses = 20 }
			expect(S.seasonStart(last, "2026-11")).toEqual({ season = "2026-11", points = 1000, best = 1000, wins = 0, losses = 0 })
			expect(S.seasonStart(with(last, { points = 450 }), "2026-11").points).toBe(450)
			expect(S.seasonStart(nil, "2026-11").points).toBe(0)
			expect(S.seasonStart(last, "2026-10")).toBe(last)
			-- The next match counts from the reset points.
			local profile = with(S.newProfile("p"), { ranked = last })
			expect(S.applyRanked(profile, { outcome = "win", opponents = 1000 }, NOV).result.before).toBe(1000)
		end)
	end)

	describe("ranked: rotation and access", function()
		it("one 3v3 mode per hour, in turn", function()
			local hour = 3600000
			local seen, n = {}, 0
			for i = 0, #S.RANKED_MODES - 1 do
				local mode = S.rankedMode(i * hour)
				if not seen[mode] then
					seen[mode] = true
					n += 1
				end
			end
			expect(n).toBe(#S.RANKED_MODES)
			expect(S.rankedMode(30 * 60000)).toBe(S.rankedMode(0))
			expect(S.msToNextRankedMode(hour - 1000)).toBe(1000)
			expect(S.RANKED_MODES)["not"].toContain("salad")
			expect(S.RANKED_MODES)["not"].toContain("harvest")
		end)

		it("opens after 5 online matches", function()
			expect(S.canPlayRanked(nil)).toBe(false)
			expect(S.canPlayRanked(with(S.newProfile("p"), { matches = 4 }))).toBe(false)
			expect(S.canPlayRanked(with(S.newProfile("p"), { matches = 5 }))).toBe(true)
		end)

		it("cleans up stored records", function()
			expect(S.sanitizeRanked({ season = "2026-11", points = 120.7, best = 50, wins = 3, losses = -1 })).toEqual({
				season = "2026-11",
				points = 120,
				best = 120,
				wins = 3,
				losses = 0,
			})
			expect(S.sanitizeRanked({ season = "x", points = 10 })).toBeNull()
			expect(S.sanitizeRanked(nil)).toBeNull()
		end)
	end)
end
