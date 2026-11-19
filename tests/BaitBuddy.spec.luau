local Bots = require("../games/06-bait-buddy/src/shared/Bots")
local Fishing = require("../games/06-bait-buddy/src/shared/Fishing")
local Net = require("../games/06-bait-buddy/src/shared/Net")
local Progress = require("../games/06-bait-buddy/src/shared/Progress")
local Session = require("../games/06-bait-buddy/src/shared/Session")
local Species = require("../games/06-bait-buddy/src/shared/Species")
local Aquarium = require("../games/06-bait-buddy/src/shared/Aquarium")
local Decor = require("../games/06-bait-buddy/src/shared/Decor")
local Shop = require("../games/06-bait-buddy/src/shared/Shop")
local Gear = require("../games/06-bait-buddy/src/shared/Gear")
local Strings = require("../games/06-bait-buddy/src/shared/Strings")
Session.init(Fishing, Bots)
Decor.init(Progress)
Shop.init(Decor)
Aquarium.init(Progress)

local function lcg(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local SIZE_INDEX = {}
for index, size in Fishing.SIZES do
	SIZE_INDEX[size] = index
end

local function fakeFish(species: string, sizeId: string, kg: number, extra)
	local size
	for _, candidate in Fishing.SIZES do
		if candidate.id == sizeId then
			size = candidate
		end
	end
	local fish =
		{ species = species, size = size, form = 1, kg = kg, shiny = false, revenge = false }
	for key, value in extra or {} do
		fish[key] = value
	end
	return fish
end

return function(test: (name: string, body: () -> ()) -> ())
	test("24 species, 8 per spot, every fish spawns as a known species", function()
		assert(#Species.list == 24, "24 species")
		for spot = 1, 3 do
			assert(#Species.ofSpot(spot) == 8, "8 species per spot")
			local sim = Fishing.new(lcg(spot), spot)
			for _ = 1, 50 do
				local fish = sim:spawnFish(true)
				assert(Species.byId[fish.species], "unknown species " .. fish.species)
			end
		end
	end)

	test("five pier species open the reef, five reef species open the abyss", function()
		local data = Progress.template()
		assert(Progress.isOpen(data, 1) and not Progress.isOpen(data, 2), "only the pier at start")
		local opened
		for index, id in { "pier_S1", "pier_S2", "pier_M1", "pier_M2" } do
			local result = Progress.catch(data, 1, fakeFish(id, "S", index))
			assert(result.opened == nil, "not yet")
		end
		local again = Progress.catch(data, 1, fakeFish("pier_S1", "S", 9))
		assert(again.opened == nil and not again.newSpecies, "a repeat species does not count")
		opened = Progress.catch(data, 1, fakeFish("pier_L1", "L", 20)).opened
		assert(opened == 2 and Progress.isOpen(data, 2), "fifth species opens the reef")
		assert(not Progress.isOpen(data, 3), "abyss still closed")
		for _, id in { "reef_S1", "reef_M1", "reef_M2", "reef_L1", "reef_XL2" } do
			opened = Progress.catch(data, 2, fakeFish(id, "M", 5)).opened
		end
		assert(opened == 3, "fifth reef species opens the abyss")
		assert(
			data.caught == 11 and data.album.pier_S1.count == 2 and data.album.pier_S1.bestKg == 9,
			"album counts"
		)
	end)

	test("a big fish that gets away comes back, and catching it clears it", function()
		local data = Progress.template()
		assert(
			not Progress.escape(data, 1, fakeFish("pier_S1", "S", 2)),
			"small fish are not marked"
		)
		assert(
			Progress.escape(data, 1, fakeFish("pier_L2", "L", 24.5, { form = 2 })),
			"big fish is marked"
		)
		local preset = Progress.revengeAt(data, 1)
		assert(
			preset and preset.size == "L" and preset.form == 2 and preset.kg == 24.5,
			"preset kept"
		)

		local session = Session.new(1, lcg(4), 1)
		session:sit(10, "bait")
		session:addRevenge(preset)
		session:addRevenge(preset)
		local revenge = 0
		local found
		for _, fish in session.sim.fish do
			if fish.revenge then
				revenge += 1
				found = fish
			end
		end
		assert(
			revenge == 1 and #session.sim.fish == Fishing.TUNING.fishCount,
			"one revenge fish replaces one fish"
		)
		assert(
			found.species == "pier_L2" and found.kg == 24.5,
			"same fish as the one that got away"
		)
		local result = Progress.catch(data, 1, found)
		assert(result.revenge and Progress.revengeAt(data, 1) == nil, "caught: revenge cleared")
	end)

	test("snapshots carry spot, sharks, forms and the revenge mark", function()
		local sim = Fishing.new(lcg(5), 3)
		sim:spawnFish(true, { size = "XL", form = 2, shiny = true, kg = 88 })
		sim.telling = true
		local snap =
			Net.decode(Net.encode(sim, { session = 3, sizeIndex = SIZE_INDEX }), Fishing.SIZES)
		assert(snap.spot == 3 and snap.telling, "spot and shake survive")
		assert(#snap.sharks == #sim.sharks and #snap.sharks > 0, "sharks are sent")
		assert(math.abs(snap.sharks[1].x - sim.sharks[1].x) < 0.01, "shark position survives")
		local last = snap.fish[#snap.fish]
		assert(
			last.revenge and last.form == 2 and last.shiny and last.kg == 88,
			"revenge fish survives"
		)
		for index, fish in sim.fish do
			assert(snap.fish[index].form == fish.form, "forms survive")
		end
	end)

	test("changing spot gives a fresh pond, never with a fish on the line", function()
		local session = Session.new(1, lcg(6), 1)
		assert(session:setSpot(2) and session.sim.spotIndex == 2, "moves to the reef")
		assert(#session.sim.sharks == 1, "the reef has a shark")
		session.sim.phase = "hooked"
		assert(not session:setSpot(1), "not while hooked")
	end)

	test("a robot pair keeps landing fish at every spot", function()
		for spot = 1, 3 do
			local session = Session.new(1, lcg(40 + spot), spot)
			local caught = 0
			for _ = 1, 60 * 600 do
				for _, event in session:step(1 / 60) do
					if event.type == "caught" then
						caught += 1
					end
				end
			end
			assert(caught >= 5, `spot {spot}: only {caught} fish in 10 minutes`)
		end
	end)
	test("shiny fish are rare (about 4%) and harder: stronger pull, shorter rests", function()
		local sim = Fishing.new(lcg(77), 1)
		local shiny = 0
		for _ = 1, 5000 do
			if sim:spawnFish(true).shiny then
				shiny += 1
			end
		end
		assert(shiny > 5000 * 0.025 and shiny < 5000 * 0.055, `shiny share {shiny / 50}%`)

		local function hooked(isShiny: boolean)
			local pond = Fishing.new(lcg(9), 1)
			table.clear(pond.fish)
			local fish = pond:spawnFish(true)
			fish.size, fish.shiny = Fishing.SIZES[3], isShiny
			pond.bait.x, pond.bait.y = 10, -30
			fish.x, fish.y = 10, -30
			pond:hook(fish, {})
			pond.dashing, pond.dashTimer = true, 0 -- the dash ends on the next step
			pond:step(1 / 60, { reel = false })
			return pond
		end
		local plain, bright = hooked(false), hooked(true)
		assert(
			math.abs(bright.pull / plain.pull - Fishing.TUNING.shinyPull) < 1e-6,
			"pulls 15% harder"
		)
		assert(
			math.abs(bright.dashTimer / plain.dashTimer - Fishing.TUNING.shinyRest) < 1e-3,
			"rests less between dashes"
		)
	end)
	test("about 5% of fish are giants, and the giant mark survives the snapshot", function()
		local sim = Fishing.new(lcg(55), 2)
		local giants = 0
		for _ = 1, 4000 do
			if sim:spawnFish(true).giant then
				giants += 1
			end
		end
		assert(giants > 4000 * 0.035 and giants < 4000 * 0.065, `giant share {giants / 40}%`)
		table.clear(sim.fish)
		local fish =
			sim:spawnFish(true, { size = "L", form = 1, shiny = false, giant = true, kg = 29 })
		local snap =
			Net.decode(Net.encode(sim, { session = 1, sizeIndex = SIZE_INDEX }), Fishing.SIZES)
		assert(fish.giant and snap.fish[1].giant and not snap.fish[1].shiny, "giant flag sent")
	end)

	test("codex: three entries per species, rarity by size and spot, pearls per catch", function()
		assert(Progress.rarity("pier_S1", "normal") == 1, "pier small is common")
		assert(Progress.rarity("abyss_XL2", "normal") == 5, "abyss huge is legendary")
		assert(
			Progress.rarity("pier_S1", "giant") == 2 and Progress.rarity("pier_S1", "shiny") == 3,
			"variants bump"
		)
		assert(Progress.rarity("reef_XL1", "shiny") == 5, "capped at legendary")

		local data = Progress.template()
		local first = Progress.catch(data, 1, fakeFish("pier_S1", "S", 2))
		assert(
			first.newSpecies and first.pearls == 1 + Progress.NEW_ENTRY_PEARLS,
			"new species bonus"
		)
		local again = Progress.catch(data, 1, fakeFish("pier_S1", "S", 2.5))
		assert(
			not again.newSpecies and again.newVariant == nil and again.pearls == 1,
			"a repeat still pays"
		)
		local giant = Progress.catch(data, 1, fakeFish("pier_S1", "S", 3, { giant = true }))
		assert(
			giant.newVariant == "giant" and giant.pearls == 2 + Progress.NEW_ENTRY_PEARLS,
			"new giant entry"
		)
		local shiny =
			Progress.catch(data, 1, fakeFish("pier_S1", "S", 4, { shiny = true, giant = true }))
		assert(shiny.newVariant == "shiny" and shiny.rarity == 3, "shiny wins over giant")
		assert(Progress.codexCount(data) == 3, "one species, all three entries")
		assert(
			data.pearls == first.pearls + again.pearls + giant.pearls + shiny.pearls,
			"pearls add up"
		)

		local old = {
			album = { pier_M1 = { count = 1, bestKg = 5, shiny = false } },
			best = {},
			escaped = {},
			caught = 1,
		}
		assert(Progress.codexCount(old) == 1, "profiles saved before giants still count")
		Progress.catch(old, 1, fakeFish("pier_M1", "M", 6))
		assert(old.pearls == 1, "pearls start from zero on old profiles")
	end)
	test("aquarium: new codex entries go on display, 12 at most, best variant shown", function()
		local data = Progress.template()
		local ids = {}
		for _, species in Species.list do
			table.insert(ids, species.id)
		end
		for index = 1, 14 do
			Progress.catch(data, 1, fakeFish(ids[index], "S", 1))
			Aquarium.afterCatch(data, ids[index])
		end
		assert(#data.tank == Aquarium.MAX, "only 12 on display")
		assert(Aquarium.toggle(data, ids[14]) == "full", "full tank refuses")
		assert(Aquarium.toggle(data, ids[1]) == "removed" and #data.tank == 11, "take one off")
		assert(Aquarium.toggle(data, ids[14]) == "added", "room again")
		assert(Aquarium.toggle(data, "abyss_XL2") == "not_caught", "only caught species")

		Progress.catch(data, 1, fakeFish(ids[2], "S", 1, { shiny = true }))
		Aquarium.afterCatch(data, ids[2])
		local index = Aquarium.indexOf(data, ids[2])
		assert(
			index and data.tank[index].variant == "shiny",
			"a shiny upgrades the fish on display"
		)

		local before = Aquarium.beauty(data)
		assert(before > 0, "beauty adds rarity")
		local view = Aquarium.view(data)
		assert(
			#view.fish == 12 and view.beauty == before and view.fish[1].kg > 0,
			"visitors see the tank"
		)
	end)

	test("aquarium likes: once per visitor per tank per day, pearls to the owner", function()
		local owner, visitor = Progress.template(), Progress.template()
		assert(not Aquarium.like(owner, 1, owner, 1, 100), "no liking your own tank")
		assert(Aquarium.like(visitor, 2, owner, 1, 100), "first like counts")
		assert(owner.likes == 1 and owner.pearls == Aquarium.LIKE_PEARLS, "owner gets pearls")
		assert(not Aquarium.like(visitor, 2, owner, 1, 100), "same day again does not count")
		assert(Aquarium.likedToday(visitor, 1, 100), "liked today")
		assert(Aquarium.like(visitor, 2, owner, 1, 101), "next day counts again")
		local old = { album = {}, best = {}, escaped = {}, caught = 0 }
		assert(
			Aquarium.like(visitor, 2, old, 3, 101) and old.pearls == Aquarium.LIKE_PEARLS,
			"old profiles work"
		)
	end)
	test("decor: bought with pearls, six ornaments shown, one background", function()
		local data = Progress.template()
		assert(Decor.buy(data, "kelp") == "poor", "no pearls yet")
		data.pearls = 1000
		assert(Decor.buy(data, "kelp") == "bought" and data.pearls == 975, "pays the price")
		assert(Decor.buy(data, "kelp") == "owned", "buys once")
		assert(Decor.buy(data, "pier_anchor") == "exclusive", "exclusives are not sold")
		assert(Decor.buy(data, "nope") == "unknown", "unknown item")
		for _, id in { "seagrass", "coral_pink", "coral_fan", "chest", "castle" } do
			assert(Decor.buy(data, id) == "bought", id)
		end
		assert(#data.decor.shown == Decor.MAX_SHOWN, "six on display")
		assert(
			Decor.buy(data, "bg_sunset") == "bought" and data.decor.background == "bg_sunset",
			"background used"
		)
		assert(
			Decor.use(data, "bg_sunset") == "cleared" and data.decor.background == nil,
			"background cleared"
		)
		assert(Decor.use(data, "kelp") == "hidden" and #data.decor.shown == 5, "hide one")
		assert(Decor.use(data, "kelp") == "shown", "show it again")
		assert(Decor.use(data, "bg_night") == "not_owned", "only owned items")

		Aquarium.init(Progress, Decor)
		local beauty = Aquarium.beauty(data)
		assert(beauty == 1 + 1 + 2 + 3 + 4 + 6, "beauty from ornaments, got " .. beauty)
		assert(#Aquarium.view(data).decor.shown == 6, "visitors see the decor")
		Aquarium.init(Progress)
	end)

	test("decor: a complete spot codex grants its exclusive once", function()
		local data = Progress.template()
		for index, species in Species.ofSpot(1) do
			Progress.catch(data, 1, fakeFish(species.id, species.size, index))
			local granted = Decor.grantExclusives(data)
			if index < 8 then
				assert(#granted == 0, "not before all 8")
			else
				assert(granted[1] == "pier_anchor", "all 8 grant the anchor")
			end
		end
		assert(
			Decor.owns(data, "pier_anchor") and table.find(data.decor.shown, "pier_anchor"),
			"shown"
		)
		assert(#Decor.grantExclusives(data) == 0, "granted once")
		local old = { album = {}, best = {}, escaped = {}, caught = 0, pearls = 40 }
		assert(Decor.buy(old, "kelp") == "bought", "old profiles work")
	end)

	test("shop: premium items only for Robux, offered once, every item named", function()
		local data = Progress.template()
		data.pearls = 10000
		assert(Decor.buy(data, "shipwreck") == "premium", "no pearls for premium")
		assert(Shop.productFor("shipwreck") == "shipwreck", "sold by a product")
		assert(Shop.offer(data, "shipwreck") == "ok", "offered")
		assert(
			Decor.grant(data, "shipwreck") and table.find(data.decor.shown, "shipwreck"),
			"granted and shown"
		)
		assert(Shop.offer(data, "shipwreck") == "owned", "not offered twice")
		assert(Shop.offer(data, "revengeNow") == "ok", "revenge is a consumable")
		assert(Shop.offer(data, "nope") == "unknown", "unknown product")
		for _, item in Decor.ITEMS do
			assert(Strings["decor_" .. item.id], "name for " .. item.id)
			assert(
				(item.premium ~= nil) == (Shop.productFor(item.id) ~= nil),
				"premium items and products match: " .. item.id
			)
			assert(not (item.premium and item.price), "premium has no pearl price: " .. item.id)
		end
		for name, product in Shop.PRODUCTS do
			assert(product.id == 0 or product.id > 0, name)
			assert(
				product.robux >= 15 and product.robux <= 199,
				"price in the plan range: " .. name
			)
			assert(not product.item or Decor.byId[product.item], "item exists: " .. name)
		end
	end)

	test("shop: prices match the created products", function()
		local fs = require("@lune/fs")
		local serde = require("@lune/serde")
		local catalog = serde.decode("json", fs.readFile("games/06-bait-buddy/products.json"))
		local seen = {}
		for _, item in catalog do
			local product = Shop.PRODUCTS[item.key]
			assert(product, "product in Shop: " .. item.key)
			assert(product.robux == item.price, "same price: " .. item.key)
			seen[item.key] = true
		end
		for name, product in Shop.PRODUCTS do
			assert(seen[name], "in products.json: " .. name)
			assert(product.id > 0, "created: " .. name)
		end
	end)

	test("gear: bought in the shop, worn one per kind, seen by the buddy", function()
		local data = Progress.template()
		assert(Gear.equip(data, "costume_shark") == "not_owned", "buy first")
		assert(Gear.equip(data, "nope") == "unknown", "unknown")
		assert(
			Gear.grant(data, "costume_shark") and not Gear.grant(data, "costume_shark"),
			"granted once"
		)
		assert(Gear.view(data).costume == "costume_shark", "worn when bought")
		Gear.grant(data, "costume_donut")
		assert(Gear.view(data).costume == "costume_donut", "one costume at a time")
		assert(
			Gear.equip(data, "costume_shark") == "equipped"
				and Gear.view(data).costume == "costume_shark",
			"switch"
		)
		assert(
			Gear.equip(data, "costume_shark") == "unequipped" and Gear.view(data).costume == nil,
			"take off"
		)
		Gear.grant(data, "line_gold")
		assert(Gear.view(data).line == "line_gold", "line worn apart from the costume")
		Shop.init(Decor, Gear)
		assert(
			Shop.offer(data, "line_gold") == "owned" and Shop.offer(data, "line_neon") == "ok",
			"offered once"
		)
		for name, product in Shop.PRODUCTS do
			assert(not product.gear or Gear.byId[product.gear], "gear exists: " .. name)
			assert(
				name == "revengeNow" or table.find(Shop.ORDER, name),
				"in the shop panel: " .. name
			)
		end
		for _, item in Gear.ITEMS do
			assert(Strings["decor_" .. item.id], "name for " .. item.id)
		end
		local old = { album = {}, best = {}, escaped = {}, caught = 0 }
		assert(Gear.view(old).costume == nil, "old profiles work")
		Shop.init(Decor)
	end)

	test("paints: bought once, put on fish on display, add beauty", function()
		local data = Progress.template()
		local pier = Species.ofSpot(1)
		Progress.catch(data, 1, fakeFish(pier[1].id, pier[1].size, 1))
		Progress.catch(data, 1, fakeFish(pier[2].id, pier[2].size, 2))
		Aquarium.afterCatch(data, pier[1].id)
		local first, second = pier[1].id, pier[2].id
		assert(Decor.paint(data, first, "paint_gold") == "not_owned", "buy first")
		data.pearls = 500
		assert(Decor.buy(data, "paint_gold") == "bought" and data.pearls == 350, "pays the price")
		assert(#data.decor.shown == 0, "a paint is not an ornament")
		assert(Decor.use(data, "paint_gold") == "pick_fish", "use asks for a fish")
		assert(Decor.paint(data, second, "paint_gold") == "not_shown", "only fish on display")
		assert(Decor.paint(data, first, "kelp") == "unknown", "kelp is not a paint")
		assert(Decor.paint(data, first, "paint_gold") == "painted", "painted")
		Aquarium.init(Progress, Decor)
		local plain = Aquarium.beauty(data) - 1
		assert(Aquarium.view(data).fish[1].paint == "paint_gold", "visitors see the paint")
		assert(
			Decor.grant(data, "paint_galaxy") and not Decor.grant(data, "paint_galaxy"),
			"shop grants once"
		)
		assert(Decor.paint(data, first, "paint_galaxy") == "painted", "repaint")
		assert(Aquarium.beauty(data) == plain + 2, "galaxy adds 2")
		Aquarium.toggle(data, first)
		assert(Aquarium.beauty(data) == 0, "off display counts nothing")
		Aquarium.toggle(data, first)
		assert(Decor.paintOf(data, first) == "paint_galaxy", "paint kept when shown again")
		assert(Decor.paint(data, first, "paint_galaxy") == "cleared", "same paint takes it off")
		assert(Aquarium.beauty(data) == plain, "back to plain")
		Aquarium.init(Progress)
	end)
end
