local Cosmetics = require("../games/02-daily-tower/src/shared/Cosmetics")
local Rng = require("../shared/client/Rng")

return function(test: (name: string, body: () -> ()) -> ())
	test("rotation is stable for a day and changes across days", function()
		local a = Cosmetics.rotation(20407, Rng)
		local b = Cosmetics.rotation(20407, Rng)
		for index, id in a do
			assert(b[index] == id, "rotation not stable")
		end
		local differentDays = 0
		for day = 20408, 20420 do
			local other = Cosmetics.rotation(day, Rng)
			if table.concat(other, ",") ~= table.concat(a, ",") then
				differentDays += 1
			end
		end
		assert(differentDays >= 12, "rotation barely changes")
	end)

	test("a year of rotations has the right size, no repeats and both kinds", function()
		local seen = {}
		for day = 20407, 20407 + 364 do
			local rotation = Cosmetics.rotation(day, Rng)
			assert(#rotation == Cosmetics.ROTATION_SIZE, "wrong rotation size")
			local ids, kinds = {}, {}
			for _, id in rotation do
				assert(not ids[id], `duplicate {id} on day {day}`)
				ids[id] = true
				local entry = Cosmetics.get(id)
				assert(entry, `unknown id {id}`)
				kinds[entry.kind] = true
				seen[id] = true
			end
			assert(kinds.trail and kinds.aura, `day {day} misses a kind`)
		end
		for _, entry in Cosmetics.items do
			if entry.exclusive then
				assert(not seen[entry.id], `exclusive {entry.id} was on sale`)
			else
				assert(seen[entry.id], `{entry.id} never on sale in a year`)
			end
		end
	end)

	test("isOnSale matches the rotation", function()
		local rotation = Cosmetics.rotation(20500, Rng)
		assert(Cosmetics.isOnSale(rotation[1], 20500, Rng), "item in rotation not on sale")
		local offSale
		for _, entry in Cosmetics.items do
			if not table.find(rotation, entry.id) then
				offSale = entry.id
				break
			end
		end
		assert(not Cosmetics.isOnSale(offSale, 20500, Rng), "item outside rotation on sale")
	end)
end
