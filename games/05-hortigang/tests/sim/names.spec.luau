-- Port of packages/sim/src/names.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("player names", function()
		it("keeps normal names, trimmed to 20 characters of letters, digits, spaces, _ and -", function()
			expect(S.cleanName("Ana")).toBe("Ana")
			expect(S.cleanName("  Couve   Furiosa 42 ")).toBe("Couve Furiosa 42")
			expect(S.cleanName("João <script>")).toBe("João script")
			expect(S.cleanName(string.rep("x", 30))).toBe(string.rep("x", 20))
			expect(S.cleanName("")).toBe("Jogador")
			expect(S.cleanName(nil)).toBe("Jogador")
		end)

		it("replaces offensive names, however they are disguised", function()
			for _, name in { "porra", "P0RR4", "p o r r a", "pooooorra", "Vai tnc", "fdp", "Caralhão", "filho da puta", "n1gg4", "nazi", "Nazista", "shit", "Shithead", "pica", "Idiota", "otário 22", "Imbecil", "Babaca", "Corno", "vadia", "Macaco", "Desgraçado", "Escroto", "lixo", "Bosta", "Pornô", "asshole", "Retardado" } do
				if S.isOffensive(name) ~= true then
					error("isOffensive(" .. name .. ") should be true")
				end
				expect(S.cleanName(name)).toBe("Jogador")
			end
		end)

		it("does not flag innocent words that contain short ones", function()
			for _, name in { "Cueca Veloz", "Pintor", "Paulo", "Rolando", "Picanha", "Computador", "Disputa", "Escuta", "Cupuaçu", "Dickens", "Grape", "Rapel", "Macacão", "Nazinha", "Shitake", "Pica-Pau", "Pica Pau 22", "Vergara", "Cornélio", "Lixeira", "Idiomas", "Bichano", "Sexta Feira", "Macarrão" } do
				if S.isOffensive(name) ~= false then
					error("isOffensive(" .. name .. ") should be false")
				end
			end
		end)
	end)

	describe("account names", function()
		it("accepts 3 to 20 characters of letters, digits, space, _ and -, tidied", function()
			expect(S.checkName("  Couve   Furiosa  ")).toEqual({ name = "Couve Furiosa", key = "couvefuriosa" })
			expect(S.checkName("João_42")).toMatchObject({ name = "João_42" })
			expect(S.checkName(string.rep("x", 20))).toMatchObject({ name = string.rep("x", 20) })
		end)

		it("says what is wrong", function()
			expect(S.checkName("")).toEqual({ problem = "short" })
			expect(S.checkName("Al")).toEqual({ problem = "short" })
			expect(S.checkName(string.rep("x", 21))).toEqual({ problem = "long" })
			expect(S.checkName("Ana!")).toEqual({ problem = "chars" })
			expect(S.checkName("12345")).toEqual({ problem = "chars" })
			expect(S.checkName("\u{410}na")).toEqual({ problem = "chars" }) -- Cyrillic А, a look-alike
			expect(S.checkName("Ana 😀")).toEqual({ problem = "chars" })
			expect(S.checkName("P0rr4 Loka")).toEqual({ problem = "offensive" })
			expect(S.checkName("Admin")).toEqual({ problem = "reserved" })
			expect(S.checkName("Suporte 1")).toEqual({ problem = "reserved" })
			expect(S.checkName("HortiGang")).toEqual({ problem = "reserved" })
			expect(S.checkName("Jogador")).toEqual({ problem = "reserved" })
			-- Starting like a reserved word is fine when it is another name.
			expect(S.checkName("Modesto")).toMatchObject({ name = "Modesto" })
		end)

		it("two names are the same regardless of case, accents, spacing and digits for letters", function()
			local same = { "Ana Maria", "anamaria", "Ána_Maria", "ANA-MARIA", "4na Maria" }
			local keys = {}
			for _, name in same do
				keys[S.nameKey(name)] = true
			end
			local n = 0
			for _ in keys do
				n += 1
			end
			expect(n).toBe(1)
			expect(S.nameKey("Ana Maria"))["not"].toBe(S.nameKey("Ana Marta"))
		end)
	end)

	describe("bot names", function()
		it("look like players, never repeat in a match, and never take a name already there", function()
			local seed = 1
			local function random()
				seed = (seed * 16807) % 2147483647
				return (seed - 1) / 2147483646
			end
			for _ = 1, 200 do
				local taken = { "Lucas10", "Couve Furiosa 42" }
				local names = S.botNames(5, taken, random)
				expect(names).toHaveLength(5)
				local keys, n = {}, 0
				for _, name in names do
					keys[S.nameKey(name)] = true
				end
				for _, name in taken do
					keys[S.nameKey(name)] = true
				end
				for _ in keys do
					n += 1
				end
				expect(n).toBe(#names + #taken)
				for _, name in names do
					expect(name)["not"].toBe("Bot")
					expect(utf8.len(name)).toBeLessThanOrEqual(20)
					expect(S.isOffensive(name)).toBe(false)
					expect(S.cleanName(name)).toBe(name)
				end
			end
		end)
	end)
end
