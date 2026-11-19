--!strict
-- Game text by key in English, Portuguese and Spanish, with {name} variables,
-- picked by the player's language and falling back to English. Roblox's
-- automatic LocalizationTable only translates fixed text, and most of our
-- text has numbers and names in the middle, so each game keeps its own
-- table of strings and formats them here.
--
-- Usage (client):
--   local Text = require(ReplicatedStorage.CommonClient.Text)
--   local T = Text.new(Strings, Text.language(Players.LocalPlayer.LocaleId))
--   label.Text = T("caught", { kg = "12.5" })
--
-- Strings: { [key] = { en = "...", pt = "...", es = "..." } }. Pure, so
-- `Text.missing` can check every table under lune.

export type Entry = { en: string, pt: string?, es: string? }
export type Strings = { [string]: Entry }

local Text = {}

Text.LANGUAGES = { "en", "pt", "es" }

-- "pt-br" -> "pt", "es-mx" -> "es", anything else -> "en".
function Text.language(localeId: string?): string
	local code = string.lower(string.sub(localeId or "", 1, 2))
	return if code == "pt" or code == "es" then code else "en"
end

-- Replaces {name} with vars.name; unknown names are left as they are.
function Text.format(template: string, vars: { [string]: any }?): string
	local result = string.gsub(template, "{(%w+)}", function(name: string): string
		local value = vars and vars[name]
		return if value == nil then "{" .. name .. "}" else tostring(value)
	end)
	return result
end

-- A translator for one language: T(key, vars) -> text. A missing key shows
-- the key itself, so it is easy to spot on screen.
function Text.new(
	strings: Strings,
	language: string
): (key: string, vars: { [string]: any }?) -> string
	return function(key: string, vars: { [string]: any }?): string
		local entry = strings[key]
		if not entry then
			return key
		end
		local template = (entry :: any)[language] or entry.en
		return Text.format(template, vars)
	end
end

local function placeholders(template: string): { [string]: boolean }
	local found = {}
	for name in string.gmatch(template, "{(%w+)}") do
		found[name] = true
	end
	return found
end

-- Problems in a strings table: "key.lang missing" or "key.lang variables
-- differ from English". Empty when every entry is complete.
function Text.missing(strings: Strings): { string }
	local problems = {}
	for key, entry in strings do
		local english = placeholders(entry.en)
		for _, language in Text.LANGUAGES do
			local template = (entry :: any)[language]
			if type(template) ~= "string" or template == "" then
				table.insert(problems, `{key}.{language} missing`)
			else
				local here = placeholders(template)
				for name in english do
					if not here[name] then
						table.insert(problems, `{key}.{language} lacks {"{"}{name}{"}"}`)
					end
				end
				for name in here do
					if not english[name] then
						table.insert(problems, `{key}.{language} has extra {"{"}{name}{"}"}`)
					end
				end
			end
		end
	end
	table.sort(problems)
	return problems
end

return Text
