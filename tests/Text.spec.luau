local Text = require("../shared/client/Text")
local BaitBuddyStrings = require("../games/06-bait-buddy/src/shared/Strings")

return function(test: (name: string, body: () -> ()) -> ())
	test("picks the language from the player's locale", function()
		assert(Text.language("pt-br") == "pt", "pt-br")
		assert(Text.language("es-mx") == "es" and Text.language("es-es") == "es", "es")
		assert(
			Text.language("en-us") == "en" and Text.language("fr-fr") == "en",
			"others fall back to English"
		)
		assert(Text.language(nil) == "en" and Text.language("") == "en", "empty locale")
	end)

	test("fills variables and falls back to English, then to the key", function()
		local T = Text.new({
			hello = { en = "Hi {name}, {n} fish", pt = "Oi {name}, {n} peixes" },
		}, "es")
		assert(T("hello", { name = "Ana", n = 3 }) == "Hi Ana, 3 fish", "Spanish missing: English")
		local P = Text.new({ hello = { en = "Hi {name}", pt = "Oi {name}" } }, "pt")
		assert(P("hello", { name = "Ana" }) == "Oi Ana", "Portuguese")
		assert(P("nope") == "nope", "unknown key shows the key")
		assert(Text.format("{a} and {b}", { a = "x" }) == "x and {b}", "unknown variable stays")
		assert(Text.format("100% {a}", { a = "50%" }) == "100% 50%", "percent signs are safe")
	end)

	test("reports missing languages and mismatched variables", function()
		local problems = Text.missing({
			ok = { en = "{a}", pt = "{a}", es = "{a}" },
			short = { en = "x", pt = "y" },
			wrong = { en = "{a}", pt = "{b}", es = "{a}" },
		})
		assert(#problems == 3, "three problems, got " .. table.concat(problems, "; "))
	end)

	test("Bait Buddy has every text in English, Portuguese and Spanish", function()
		local problems = Text.missing(BaitBuddyStrings)
		assert(#problems == 0, table.concat(problems, "; "))
	end)
end
