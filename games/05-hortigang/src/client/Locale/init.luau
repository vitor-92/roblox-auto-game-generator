--!nocheck
-- Interface language: Portuguese (the source), English and Spanish.
--
--   local Locale = require(<client>.Locale)
--   local L = Locale.t
--   L("Jogar online")                          -- "Play online" / "Jugar en línea" / "Jogar online"
--   L("Faltam {n} partidas", { n = 3 })        -- placeholders {name} are filled from the table
--   Locale.plural(n, "{n} partida", "{n} partidas")
--   Locale.set("en") / Locale.lang             -- "pt" | "en" | "es"
--   Locale.detect(localeId)                     -- "pt-br" -> "pt", "es-mx" -> "es", anything else -> "en"
--
-- Keys are the Portuguese text as it appears in the game (sim data included: mode names, skin
-- names...), so call sites stay readable and the sim keeps its data untouched. Translations live in
-- the part modules next to this file, one table per area: `["pt text"] = { en = "...", es = "..." }`.
-- A text with no entry is shown as is (Portuguese). With `Locale.debug = true` every such miss is
-- recorded in `Locale.misses` (the tests turn it on and fail when anything was missed).
local Locale = {}

Locale.LANGS = { "pt", "en", "es" }
Locale.NAMES = { pt = "Português", en = "English", es = "Español" }
Locale.lang = "pt"
Locale.debug = false
Locale.misses = {}

-- Part modules (children of this module), merged into one table.
Locale.PARTS = { "common", "sim", "server", "menu", "screens", "hud" }

local strings = {}
Locale.strings = strings
Locale.sources = {} -- pt text -> part name (for the tests)
Locale.conflicts = {} -- texts defined differently in two parts

for _, name in Locale.PARTS do
	local module = script:FindFirstChild(name)
	if module then
		for pt, entry in require(module) do
			local previous = strings[pt]
			if previous and (previous.en ~= entry.en or previous.es ~= entry.es) then
				table.insert(Locale.conflicts, `{pt} ({Locale.sources[pt]} / {name})`)
			end
			if not previous then
				strings[pt] = entry
				Locale.sources[pt] = name
			end
		end
	end
end

function Locale.isLang(lang)
	return lang == "pt" or lang == "en" or lang == "es"
end

function Locale.set(lang)
	Locale.lang = if Locale.isLang(lang) then lang else "en"
end

-- A Roblox locale id ("pt-br", "es-es", "en-us"...) as one of ours.
function Locale.detect(localeId)
	local id = string.lower(tostring(localeId or ""))
	if string.sub(id, 1, 2) == "pt" then
		return "pt"
	elseif string.sub(id, 1, 2) == "es" then
		return "es"
	end
	return "en"
end

local function fill(text, vars)
	if vars == nil then
		return text
	end
	return (string.gsub(text, "{([%w_]+)}", function(key)
		local v = vars[key]
		if v == nil then
			return nil
		end
		return tostring(v)
	end))
end

-- The text in the current language, with its {placeholders} filled from `vars`.
function Locale.t(text, vars)
	if type(text) ~= "string" then
		return tostring(text or "")
	end
	local entry = strings[text]
	local out = text
	if entry then
		local lang = Locale.lang
		if lang ~= "pt" then
			local translated = entry[lang]
			if translated then
				out = translated
			elseif Locale.debug then
				Locale.misses[`{lang}: {text}`] = true
			end
		end
	elseif Locale.debug and text ~= "" then
		Locale.misses[text] = true
	end
	return fill(out, vars)
end

-- Whether a text has an entry (for code that shows something else when it does not).
function Locale.has(text)
	return strings[text] ~= nil
end

-- `one` when n is 1, `many` otherwise; both may use {n} (and anything in `vars`).
function Locale.plural(n, one, many, vars)
	local v = { n = n }
	for k, x in vars or {} do
		v[k] = x
	end
	return Locale.t(if n == 1 then one else many, v)
end

-- 6 -> "6", 5.5 -> "5,5" (one decimal at most; a point in English).
function Locale.decimal(n)
	local r = math.floor(n * 10 + 0.5) / 10
	local s = if r == math.floor(r) then tostring(math.floor(r)) else string.format("%.1f", r)
	if Locale.lang == "en" then
		return s
	end
	return (string.gsub(s, "%.", ","))
end

local MONTHS = { "Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro" }

-- "2026-11" -> "Temporada de Novembro 2026" / "November 2026 Season" / "Temporada de Noviembre 2026".
function Locale.seasonName(season)
	local year, month = string.match(tostring(season or ""), "^(%d+)%-(%d+)$")
	local name = month and MONTHS[tonumber(month)]
	if not name then
		return Locale.t("Temporada")
	end
	return Locale.t("Temporada de {month} {year}", { month = Locale.t(name), year = year })
end

-- A rank from S.rankOf: "Ouro II" / "Gold II".
function Locale.rankName(rank)
	if not rank or not rank.tier then
		return ""
	end
	local tier = Locale.t(rank.tier.name)
	return if rank.division then `{tier} {rank.division}` else tier
end

-- Every entry missing English or Spanish, or whose placeholders differ from the Portuguese.
function Locale.problems()
	local out = {}
	local function placeholders(s)
		local set = {}
		for key in string.gmatch(s, "{([%w_]+)}") do
			set[key] = true
		end
		return set
	end
	local function sameSet(a, b)
		for k in a do
			if not b[k] then
				return false
			end
		end
		for k in b do
			if not a[k] then
				return false
			end
		end
		return true
	end
	for pt, entry in strings do
		local want = placeholders(pt)
		for _, lang in { "en", "es" } do
			local s = entry[lang]
			if type(s) ~= "string" or s == "" then
				table.insert(out, `{lang} missing: {pt}`)
			elseif not sameSet(want, placeholders(s)) then
				table.insert(out, `{lang} placeholders differ: {pt}`)
			end
		end
	end
	for _, c in Locale.conflicts do
		table.insert(out, "conflict: " .. c)
	end
	table.sort(out)
	return out
end

return Locale
