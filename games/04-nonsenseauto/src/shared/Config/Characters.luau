--!strict
-- Original characters only (no third-party memes). Order defines the economy tier:
-- later entries earn and cost exponentially more. See tierIncome / tierPrice.

export type Look = {
	shape: string, -- "ball" | "block" | "egg" | "cylinder" | "tall" | "flat"
	color: Color3,
	accent: Color3,
	extras: { string },
}

export type Character = {
	id: string,
	name: { pt: string, en: string },
	rarity: string,
	tier: number,
	income: number, -- coins per second (Normal size, no mutation)
	price: number, -- base conveyor price
	look: Look,
}

local rgb = Color3.fromRGB

type Def = { id: string, pt: string, en: string, rarity: string, look: Look }

local function look(shape: string, color: Color3, accent: Color3, extras: { string }): Look
	return { shape = shape, color = color, accent = accent, extras = extras }
end

local defs: { Def } = {
	-- Common
	{
		id = "pigeon_accountant",
		pt = "Pombo Contador",
		en = "Accountant Pigeon",
		rarity = "Common",
		look = look("egg", rgb(140, 145, 160), rgb(255, 170, 40), { "beak", "glasses", "tie", "legs" }),
	},
	{
		id = "flying_slipper",
		pt = "Chinelo Voador",
		en = "Flying Slipper",
		rarity = "Common",
		look = look("flat", rgb(40, 170, 90), rgb(255, 230, 60), { "wings" }),
	},
	{
		id = "philosopher_toaster",
		pt = "Torradeira Filosófica",
		en = "Philosopher Toaster",
		rarity = "Common",
		look = look("block", rgb(200, 200, 210), rgb(150, 90, 40), { "toast", "glasses", "legs" }),
	},
	{
		id = "sad_sock",
		pt = "Meia Deprimida",
		en = "Depressed Sock",
		rarity = "Common",
		look = look("tall", rgb(240, 240, 240), rgb(220, 60, 60), { "stripes", "tear" }),
	},
	{
		id = "dancing_broom",
		pt = "Vassoura Dançarina",
		en = "Dancing Broom",
		rarity = "Common",
		look = look("cylinder", rgb(170, 120, 60), rgb(240, 210, 90), { "bristles", "arms", "hat" }),
	},
	{
		id = "nervous_snail",
		pt = "Caracol Nervoso",
		en = "Nervous Snail",
		rarity = "Common",
		look = look("ball", rgb(230, 170, 90), rgb(120, 200, 110), { "shell", "antenna", "sweat" }),
	},
	{
		id = "gossip_bucket",
		pt = "Balde Fofoqueiro",
		en = "Gossip Bucket",
		rarity = "Common",
		look = look("cylinder", rgb(60, 120, 220), rgb(200, 200, 200), { "handle", "bigmouth" }),
	},
	{
		id = "lost_sneaker",
		pt = "Tênis Perdido",
		en = "Lost Sneaker",
		rarity = "Common",
		look = look("flat", rgb(240, 80, 80), rgb(255, 255, 255), { "laces", "legs" }),
	},
	{
		id = "shy_roll",
		pt = "Rolo Tímido",
		en = "Shy Roll",
		rarity = "Common",
		look = look("cylinder", rgb(250, 250, 245), rgb(255, 150, 170), { "blush", "arms" }),
	},
	{
		id = "angry_lettuce",
		pt = "Alface Raivosa",
		en = "Angry Lettuce",
		rarity = "Common",
		look = look("ball", rgb(110, 200, 80), rgb(60, 140, 40), { "leaves", "angry", "legs" }),
	},
	{
		id = "sleepy_rock",
		pt = "Pedra Sonolenta",
		en = "Sleepy Rock",
		rarity = "Common",
		look = look("egg", rgb(120, 115, 110), rgb(80, 80, 200), { "nightcap", "sleepy" }),
	},
	{
		id = "confused_spoon",
		pt = "Colher Confusa",
		en = "Confused Spoon",
		rarity = "Common",
		look = look("tall", rgb(210, 215, 225), rgb(255, 220, 60), { "question", "arms" }),
	},

	-- Rare
	{
		id = "turbo_capybara",
		pt = "Capivara Turbo",
		en = "Turbo Capybara",
		rarity = "Rare",
		look = look("egg", rgb(150, 100, 60), rgb(255, 80, 40), { "ears", "jetpack", "legs" }),
	},
	{
		id = "union_pineapple",
		pt = "Abacaxi Sindicalista",
		en = "Union Pineapple",
		rarity = "Rare",
		look = look("egg", rgb(240, 190, 40), rgb(60, 160, 60), { "leaves", "sign", "arms" }),
	},
	{
		id = "needy_fridge",
		pt = "Geladeira Carente",
		en = "Needy Fridge",
		rarity = "Rare",
		look = look("tall", rgb(235, 240, 245), rgb(255, 120, 160), { "handle", "heart", "arms" }),
	},
	{
		id = "karaoke_cactus",
		pt = "Cacto Karaokê",
		en = "Karaoke Cactus",
		rarity = "Rare",
		look = look("cylinder", rgb(60, 170, 80), rgb(40, 40, 40), { "spikes", "mic", "arms" }),
	},
	{
		id = "ninja_banana",
		pt = "Banana Ninja",
		en = "Ninja Banana",
		rarity = "Rare",
		look = look("tall", rgb(255, 225, 60), rgb(30, 30, 30), { "headband", "arms", "legs" }),
	},
	{
		id = "influencer_frog",
		pt = "Sapo Influencer",
		en = "Influencer Frog",
		rarity = "Rare",
		look = look("ball", rgb(80, 200, 90), rgb(255, 100, 200), { "phone", "glasses", "legs" }),
	},
	{
		id = "jet_shrimp",
		pt = "Camarão a Jato",
		en = "Jet Shrimp",
		rarity = "Rare",
		look = look("egg", rgb(255, 120, 90), rgb(120, 120, 140), { "antenna", "jetpack", "tail" }),
	},
	{
		id = "detective_potato",
		pt = "Batata Detetive",
		en = "Detective Potato",
		rarity = "Rare",
		look = look("egg", rgb(190, 150, 90), rgb(110, 80, 50), { "hat", "magnifier", "arms" }),
	},
	{
		id = "opera_cow",
		pt = "Vaca Cantora de Ópera",
		en = "Opera Cow",
		rarity = "Rare",
		look = look("block", rgb(250, 250, 250), rgb(40, 40, 40), { "spots", "horns", "bigmouth", "legs" }),
	},
	{
		id = "rocket_duck",
		pt = "Pato Foguete",
		en = "Rocket Duck",
		rarity = "Rare",
		look = look("egg", rgb(255, 230, 70), rgb(255, 140, 30), { "beak", "jetpack", "wings" }),
	},

	-- Epic
	{
		id = "astronaut_pastel",
		pt = "Pastel Astronauta",
		en = "Astronaut Pastel",
		rarity = "Epic",
		look = look("flat", rgb(235, 190, 100), rgb(220, 230, 255), { "helmet", "arms", "legs" }),
	},
	{
		id = "emotional_brick",
		pt = "Tijolo Emocionado",
		en = "Emotional Brick",
		rarity = "Epic",
		look = look("block", rgb(180, 80, 50), rgb(90, 160, 255), { "tear", "heart", "arms" }),
	},
	{
		id = "realtor_chicken",
		pt = "Galinha Corretora",
		en = "Realtor Chicken",
		rarity = "Epic",
		look = look("egg", rgb(250, 250, 240), rgb(230, 50, 50), { "beak", "comb", "tie", "sign" }),
	},
	{
		id = "viking_microwave",
		pt = "Micro-ondas Viking",
		en = "Viking Microwave",
		rarity = "Epic",
		look = look("block", rgb(60, 60, 70), rgb(230, 230, 230), { "horns", "beard", "arms" }),
	},
	{
		id = "dj_watermelon",
		pt = "Melancia DJ",
		en = "DJ Watermelon",
		rarity = "Epic",
		look = look("ball", rgb(50, 150, 60), rgb(240, 60, 80), { "headphones", "glasses", "arms" }),
	},
	{
		id = "coach_goat",
		pt = "Bode Coach",
		en = "Coach Goat",
		rarity = "Epic",
		look = look("egg", rgb(230, 225, 210), rgb(90, 70, 50), { "horns", "beard", "whistle", "legs" }),
	},
	{
		id = "skater_sloth",
		pt = "Preguiça Skatista",
		en = "Skater Sloth",
		rarity = "Epic",
		look = look("egg", rgb(140, 110, 80), rgb(255, 80, 180), { "skate", "sleepy", "arms" }),
	},
	{
		id = "lawyer_crab",
		pt = "Caranguejo Advogado",
		en = "Lawyer Crab",
		rarity = "Epic",
		look = look("flat", rgb(230, 70, 50), rgb(40, 40, 60), { "claws", "tie", "glasses", "legs" }),
	},

	-- Legendary
	{
		id = "mafia_couch",
		pt = "Sofá Mafioso",
		en = "Mafia Couch",
		rarity = "Legendary",
		look = look("block", rgb(120, 30, 40), rgb(30, 30, 30), { "hat", "mustache", "arms" }),
	},
	{
		id = "enlightened_cone",
		pt = "Cone Iluminado",
		en = "Enlightened Cone",
		rarity = "Legendary",
		look = look("cylinder", rgb(255, 120, 20), rgb(255, 255, 255), { "stripes", "halo", "sparkles" }),
	},
	{
		id = "cyborg_coxinha",
		pt = "Coxinha Ciborgue",
		en = "Cyborg Coxinha",
		rarity = "Legendary",
		look = look("egg", rgb(220, 150, 60), rgb(120, 220, 255), { "visor", "antenna", "arms" }),
	},
	{
		id = "pirate_washer",
		pt = "Máquina de Lavar Pirata",
		en = "Pirate Washing Machine",
		rarity = "Legendary",
		look = look("block", rgb(240, 240, 250), rgb(30, 30, 30), { "porthole", "piratehat", "eyepatch" }),
	},
	{
		id = "imperial_penguin_chef",
		pt = "Pinguim Chef Imperial",
		en = "Imperial Penguin Chef",
		rarity = "Legendary",
		look = look("egg", rgb(30, 30, 40), rgb(255, 255, 255), { "belly", "beak", "chefhat", "wings" }),
	},
	{
		id = "thunder_hamster",
		pt = "Hamster Trovão",
		en = "Thunder Hamster",
		rarity = "Legendary",
		look = look("ball", rgb(240, 190, 120), rgb(255, 255, 80), { "ears", "bolt", "sparkles", "legs" }),
	},

	-- Mythic
	{
		id = "anvil_king",
		pt = "Rei Bigorna Supremo",
		en = "Supreme Anvil King",
		rarity = "Mythic",
		look = look("block", rgb(70, 70, 80), rgb(255, 210, 40), { "crown", "cape", "mustache" }),
	},
	{
		id = "galactic_pigeon_ceo",
		pt = "Pombo CEO Galáctico",
		en = "Galactic CEO Pigeon",
		rarity = "Mythic",
		look = look("egg", rgb(90, 60, 180), rgb(255, 255, 255), { "beak", "helmet", "tie", "sparkles" }),
	},
	{
		id = "quantum_sandwich",
		pt = "Sanduíche Quântico",
		en = "Quantum Sandwich",
		rarity = "Mythic",
		look = look("flat", rgb(230, 190, 120), rgb(120, 255, 120), { "layers", "orbit", "glasses" }),
	},

	-- Secret
	{
		id = "absolute_nonsense",
		pt = "O Absurdo Absoluto",
		en = "The Absolute Nonsense",
		rarity = "Secret",
		look = look("ball", rgb(20, 20, 30), rgb(20, 255, 200), { "halo", "orbit", "crown", "sparkles", "wings" }),
	},
}

-- Economy curve -------------------------------------------------------------

local function roundSignificant(value: number, digits: number): number
	if value < 10 then
		return math.max(1, math.floor(value + 0.5))
	end
	local magnitude = 10 ^ (math.floor(math.log10(value)) - digits + 1)
	return math.floor(value / magnitude + 0.5) * magnitude
end

local function tierIncome(tier: number): number
	return roundSignificant(2 * 1.55 ^ (tier - 1), 2)
end

local function tierPrice(tier: number): number
	return roundSignificant(tierIncome(tier) * 15 * 1.09 ^ (tier - 1), 2)
end

-- Build ---------------------------------------------------------------------

local list: { Character } = {}
local byId: { [string]: Character } = {}
local byRarity: { [string]: { Character } } = {}

for tier, def in defs do
	local character: Character = {
		id = def.id,
		name = { pt = def.pt, en = def.en },
		rarity = def.rarity,
		tier = tier,
		income = tierIncome(tier),
		price = tierPrice(tier),
		look = def.look,
	}
	table.insert(list, character)
	byId[def.id] = character
	byRarity[def.rarity] = byRarity[def.rarity] or {}
	table.insert(byRarity[def.rarity], character)
end

return {
	list = list,
	byId = byId,
	byRarity = byRarity,
	STARTER_ID = "pigeon_accountant",
}
