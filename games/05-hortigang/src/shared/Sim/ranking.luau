--!nocheck
-- Port of packages/sim/src/ranking.ts
-- Ranked play ("Ranqueada"): online 3v3 matches that move the player's ranking points up or down.
--
-- - One mode at a time, changing every hour (`rankedMode`), so the few players online meet in one queue.
-- - Points start at 0; tiers of 300 points (Bronze, Prata, Ouro, Platina, Diamante), each split in
--   divisions III, II and I of 100 points; Mestre from 1500 on, without divisions.
-- - A win gives more points against stronger opponents and fewer against weaker ones (Elo-like), within
--   limits; a loss takes points the same way. Bronze loses half (new players are not punished much).
--   Leaving a ranked match before the end is a loss.
-- - Bots complete teams when nobody else shows up, as strong as the room's players: easy in Bronze and
--   Prata, medium in Ouro and Platina, hard from Diamante on (`rankedBotLevel`). A match without a single
--   person on the other team moves half the points (beating bots is not a way up).
-- - Seasons are calendar months (UTC). A new season resets softly: points above Ouro halve their way
--   back towards Ouro (`seasonStart`).
--
-- Pure rules on plain data (the server applies them when a match ends; the menu shows them).
-- JS `Date` is replaced by the civil-calendar arithmetic below (UTC only, which is all TS uses).
return function(S)
	-- Modes of ranked play, one per hour in this order.
	S.RANKED_MODES = { "food-fight", "hill", "compost", "melon", "potato" }
	S.RANKED_ROTATION_MINUTES = 60
	-- Online matches before ranked opens (learn the game first).
	S.RANKED_MIN_MATCHES = 5
	-- Seconds a ranked room waits for people before bots complete it.
	S.RANKED_WAIT_SECONDS = 20
	-- Ranked rooms only take players this close in points (when the room has someone already).
	S.RANKED_POINTS_GAP = 400

	local DAY_MS = 86400000

	-- Days since 1970-01-01 of a UTC date (month 1..12). Howard Hinnant's days_from_civil.
	local function daysFromCivil(y, m, d)
		y = if m <= 2 then y - 1 else y
		local era = math.floor(y / 400)
		local yoe = y - era * 400
		local mp = (m + 9) % 12
		local doy = math.floor((153 * mp + 2) / 5) + d - 1
		local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
		return era * 146097 + doe - 719468
	end

	-- UTC year and month (1..12) of a day count since 1970-01-01.
	local function civilFromDays(z)
		z += 719468
		local era = math.floor(z / 146097)
		local doe = z - era * 146097
		local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
		local y = yoe + era * 400
		local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
		local mp = math.floor((5 * doy + 2) / 153)
		local m = if mp < 10 then mp + 3 else mp - 9
		return (if m <= 2 then y + 1 else y), m
	end

	-- The ranked mode at a given time (milliseconds since the epoch).
	function S.rankedMode(nowMs)
		local slot = math.floor(nowMs / (S.RANKED_ROTATION_MINUTES * 60000))
		-- Luau's % is already non-negative for a positive divisor, like ((a % n) + n) % n.
		return S.RANKED_MODES[slot % #S.RANKED_MODES + 1]
	end

	-- Milliseconds until the ranked mode changes.
	function S.msToNextRankedMode(nowMs)
		local period = S.RANKED_ROTATION_MINUTES * 60000
		return period - (nowMs % period)
	end

	-- The season of a moment: its calendar month in UTC, like "2026-11".
	function S.seasonOf(nowMs)
		local y, m = civilFromDays(math.floor(nowMs / DAY_MS))
		return `{y}-{string.format("%02d", m)}`
	end

	-- Milliseconds until the season ends (the next month starts, UTC).
	function S.msToSeasonEnd(nowMs)
		local y, m = civilFromDays(math.floor(nowMs / DAY_MS))
		m += 1
		if m > 12 then
			y, m = y + 1, 1
		end
		return daysFromCivil(y, m, 1) * DAY_MS - nowMs
	end

	local MONTHS = { "Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro" }
	-- "Temporada de Novembro 2026".
	function S.seasonName(season)
		local parts = string.split(season, "-")
		local year, month = parts[1], parts[2]
		local index = month and tonumber(month)
		local name = index and MONTHS[index] or "?"
		return `Temporada de {name} {year}`
	end

	-- Tiers from the lowest. Each but Mestre has divisions III, II, I of 100 points.
	S.TIERS = {
		{ id = "bronze", name = "Bronze", from = 0, icon = "🥉", color = "#c58a4f" },
		{ id = "silver", name = "Prata", from = 300, icon = "🥈", color = "#cfd8dc" },
		{ id = "gold", name = "Ouro", from = 600, icon = "🥇", color = "#ffc928" },
		{ id = "platinum", name = "Platina", from = 900, icon = "💠", color = "#7fe0d4" },
		{ id = "diamond", name = "Diamante", from = 1200, icon = "💎", color = "#7cb8ff" },
		{ id = "master", name = "Mestre", from = 1500, icon = "👑", color = "#ce93d8" },
	}
	local DIVISION_POINTS = 100
	local DIVISIONS = { "III", "II", "I" }

	-- Where some points stand: tier, division (nil for Mestre) and the full name ("Ouro II").
	function S.rankOf(points)
		local tier = S.TIERS[1]
		for i = #S.TIERS, 1, -1 do
			if points >= S.TIERS[i].from then
				tier = S.TIERS[i]
				break
			end
		end
		if tier.id == "master" then
			return { tier = tier, division = nil, name = tier.name }
		end
		local division = DIVISIONS[math.min(2, math.floor((points - tier.from) / DIVISION_POINTS)) + 1]
		return { tier = tier, division = division, name = `{tier.name} {division}` }
	end

	-- How hard the bots completing a ranked room play, by the average points of its people.
	function S.rankedBotLevel(points)
		local tier = S.rankOf(points).tier.id
		if tier == "bronze" or tier == "silver" then
			return "easy"
		end
		if tier == "gold" or tier == "platinum" then
			return "medium"
		end
		return "hard"
	end

	-- Points where the soft reset starts pulling down: the start of Ouro.
	S.SEASON_RESET_FLOOR = 600

	-- The record for `season`: the stored one if it is that season's, otherwise a new season that starts
	-- from the old points softly reset (above Ouro, half of what was above it).
	function S.seasonStart(previous, season)
		if previous and previous.season == season then
			return previous
		end
		local old = if previous then previous.points else 0
		local points = if old > S.SEASON_RESET_FLOOR
			then math.floor(S.SEASON_RESET_FLOOR + (old - S.SEASON_RESET_FLOOR) / 2)
			else old
		return { season = season, points = points, best = points, wins = 0, losses = 0 }
	end

	-- The profile's ranked record for the season (fresh season applied, nothing stored).
	function S.rankedOf(profile, season)
		return S.seasonStart(profile.ranked, season)
	end

	local K = 40
	local MIN_WIN = 10
	local MAX_WIN = 35
	local MIN_LOSS = 8
	local MAX_LOSS = 30

	-- Points a match moves: + for a win, - for a loss, 0 for a draw.
	-- `match` is `{ outcome, opponents (nil: only bots there), left? }`.
	function S.pointsDelta(points, match)
		local outcome = if match.left then "loss" else match.outcome
		if outcome == "draw" then
			return 0
		end
		-- Elo-like: the chance of winning against the other team's average (bots: an even match).
		local opponents = if match.opponents ~= nil then match.opponents else points
		local expected = 1 / (1 + 10 ^ ((opponents - points) / 400))
		local delta = if outcome == "win"
			then math.min(MAX_WIN, math.max(MIN_WIN, S.round(K * (1 - expected))))
			else -math.min(MAX_LOSS, math.max(MIN_LOSS, S.round(K * expected)))
		if outcome == "loss" and points < S.TIERS[2].from then
			delta = math.ceil(delta / 2)
		end
		if match.opponents == nil then
			delta = if delta > 0 then math.ceil(delta / 2) else math.floor(delta / 2)
		end
		-- Never below zero.
		return math.max(-points, delta)
	end

	-- Applies a ranked match to the profile, in the season of `nowMs`. Returns `{ profile, result }`.
	function S.applyRanked(profile, match, nowMs)
		local season = S.seasonOf(nowMs)
		local state = S.rankedOf(profile, season)
		local delta = S.pointsDelta(state.points, match)
		local outcome = if match.left then "loss" else match.outcome
		local points = state.points + delta
		local ranked = {
			season = season,
			points = points,
			best = math.max(state.best, points),
			wins = state.wins + (if outcome == "win" then 1 else 0),
			losses = state.losses + (if outcome == "loss" then 1 else 0),
		}
		local out = table.clone(profile)
		out.ranked = ranked
		return {
			profile = out,
			result = { season = season, before = state.points, after = points, delta = delta, outcome = outcome },
		}
	end

	-- Whether the profile may play ranked (enough online matches first).
	function S.canPlayRanked(profile)
		return profile ~= nil and profile.matches >= S.RANKED_MIN_MATCHES
	end

	local function count(n)
		if type(n) == "number" and n == n and n ~= math.huge and n > 0 then
			return math.floor(n)
		end
		return 0
	end

	-- A ranked record read from storage or the network (nil when there is none).
	function S.sanitizeRanked(raw)
		if type(raw) ~= "table" then
			return nil
		end
		local r = raw
		if type(r.season) ~= "string" or not string.match(r.season, "^%d%d%d%d%-%d%d$") then
			return nil
		end
		local points = math.min(count(r.points), 100000)
		return {
			season = r.season,
			points = points,
			best = math.max(points, math.min(count(r.best), 100000)),
			wins = count(r.wins),
			losses = count(r.losses),
		}
	end

	-- How many players the ranking lists.
	S.RANKING_SIZE = 100
end
