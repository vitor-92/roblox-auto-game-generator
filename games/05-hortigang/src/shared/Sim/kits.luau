--!nocheck
-- Port of packages/sim/src/kits.ts
-- Attack and super definitions per character. Behavior comes from data: each
-- ability is one of a few generic types (projectile, melee, dash, spin, summon) so new
-- characters mostly reuse existing systems.
--
-- Values are first guesses for the prototype; tune via bot-vs-bot simulations.
-- Tuples stay tuples: `falloff = { near, far }` (falloff[1] / falloff[2]).
return function(S)
	-- A burning zone hurts whoever is inside it this often.
	S.ZONE_PULSE_SECONDS = 0.5

	local function of(perHit, hits)
		hits = hits or 1
		return { perHit = perHit, hits = hits, total = perHit * hits }
	end

	-- Damage of one use of an ability, for the character screen: `perHit` for each projectile (or the
	-- hit itself) and `hits` projectiles per use. A spin counts its whole duration.
	function S.abilityDamage(ability)
		local t = ability.type
		if t == "projectile" then
			local explosion = ability.projectile.explosion
			return of(ability.projectile.damage + (if explosion then explosion.damage else 0), ability.count)
		elseif t == "melee" then
			return of(ability.damage)
		elseif t == "dash" then
			local explosion = ability.endExplosion
			return of(ability.contactDamage + (if explosion then explosion.damage else 0))
		elseif t == "spin" then
			return of(S.round(ability.damagePerSecond * ability.seconds))
		elseif t == "summon" then
			local explosion = ability.deathExplosion
			return of(if explosion then explosion.damage else 0)
		end
		return nil
	end

	-- Damage per second of the basic attack, firing nonstop: one attack per reload (or per fire
	-- interval, if slower). The number on the character screen.
	function S.sustainedDps(kit)
		return S.round(S.abilityDamage(kit.attack).total / math.max(kit.reloadSeconds, kit.fireIntervalSeconds))
	end

	-- Rough distance at which an ability is useful; bots use it to decide when to act.
	function S.abilityRange(ability)
		local t = ability.type
		if t == "projectile" then
			return ability.projectile.range
		elseif t == "melee" then
			return ability.range
		elseif t == "dash" then
			return ability.distance
		elseif t == "spin" then
			return ability.radius
		elseif t == "summon" then
			-- Worth using when the summoned unit would have something to shoot at.
			return ability.range + S.CHARACTERS[ability.unit].range
		end
		return nil
	end

	local CARROT_SNIPER = {
		attack = {
			type = "projectile",
			projectile = {
				kind = "carrot-shot",
				speed = 30,
				radius = 0.15,
				damage = 715,
				range = 10,
				pierce = 1,
				bounces = 0,
				knockback = 3,
				falloff = { 0.6, 1.4 },
			},
			count = 1,
			spread = 0,
			recoil = 6,
		},
		super = {
			type = "projectile",
			projectile = {
				kind = "carrot-slice",
				speed = 16,
				radius = 0.35,
				damage = 500,
				range = 16,
				pierce = 0,
				bounces = 2,
				knockback = 6,
			},
			count = 7,
			spread = 1.1,
			recoil = 10,
		},
		maxAmmo = 3,
		reloadSeconds = 1.7,
		fireIntervalSeconds = 0.4,
		superChargeDamage = 3000,
		provisional = false,
	}

	local BROCCOLI_TANK = {
		attack = {
			type = "projectile",
			projectile = {
				kind = "broccoli-floret",
				speed = 13,
				radius = 0.3,
				damage = 0,
				range = 3.5,
				pierce = 0,
				bounces = 0,
				knockback = 0,
				lob = true,
				explosion = { radius = 1.5, damage = 840, knockback = 4 },
			},
			count = 1,
			spread = 0,
			recoil = 0,
		},
		super = {
			type = "projectile",
			projectile = {
				kind = "broccoli-seed",
				speed = 12,
				radius = 0.45,
				damage = 0,
				range = 6,
				pierce = 0,
				bounces = 0,
				knockback = 0,
				lob = true,
				explosion = { radius = 2.6, damage = 500, knockback = 7 },
				zone = { kind = "broccoli-forest", radius = 2.6, durationSeconds = 6, slow = 0.45 },
			},
			count = 1,
			spread = 0,
			recoil = 0,
		},
		maxAmmo = 3,
		reloadSeconds = 1.4,
		fireIntervalSeconds = 0.55,
		superChargeDamage = 3000,
		provisional = false,
	}

	local TOMATO_KAMIKAZE = {
		attack = {
			type = "melee",
			kind = "tomato-headbutt",
			range = 1.5,
			arc = 1.4,
			damage = 900,
			knockback = 6,
			lunge = 9,
		},
		super = {
			type = "dash",
			kind = "tomato-burst",
			distance = 5.5,
			aimedDistance = true,
			speed = 18,
			contactRadius = 0.2,
			contactDamage = 0,
			contactKnockback = 0,
			bounces = 0,
			endOnContact = true,
			endExplosion = { radius = 2.6, damage = 1550, knockback = 10, allyKnockback = 8 },
			transform = { form = "sauce", seconds = 4, speedMultiplier = 0.75, slowRadius = 1.4, slow = 0.4, hpOnReturn = 0.5 },
		},
		maxAmmo = 3,
		reloadSeconds = 1.2,
		fireIntervalSeconds = 0.45,
		superChargeDamage = 3000,
		provisional = false,
	}

	local CORN_POPPER = {
		attack = {
			type = "projectile",
			projectile = {
				kind = "popcorn",
				speed = 15,
				radius = 0.18,
				damage = 200,
				range = 6.5,
				pierce = 0,
				bounces = 0,
				knockback = 0.3,
			},
			count = 5,
			spread = 0.46,
			jitter = 0.12,
			recoil = 1.5,
		},
		super = {
			type = "dash",
			kind = "popcorn-ball",
			distance = 16,
			aimedDistance = false,
			speed = 11,
			contactRadius = 0.5,
			contactDamage = 750,
			contactKnockback = 9,
			bounces = 3,
			endOnContact = false,
		},
		maxAmmo = 4,
		reloadSeconds = 0.85,
		fireIntervalSeconds = 0.4,
		superChargeDamage = 3200,
		heat = {
			perShot = 0.15,
			coolPerSecond = 0.35,
			coolDelaySeconds = 0.8,
			explosion = { radius = 2.2, damage = 650, knockback = 7 },
			selfDamage = 300,
			jamSeconds = 2,
		},
		provisional = false,
	}

	local ET_ABDUCTOR = {
		attack = {
			type = "projectile",
			projectile = {
				kind = "et-zap",
				speed = 32,
				radius = 0.15,
				damage = 700,
				range = 7,
				pierce = 0,
				bounces = 0,
				knockback = 1,
				chain = { jumps = 2, range = 4, damageFactor = 0.7 },
			},
			count = 1,
			spread = 0,
			recoil = 0,
		},
		super = {
			type = "projectile",
			projectile = {
				kind = "tractor-beam",
				speed = 26,
				radius = 0.35,
				damage = 400,
				range = 9,
				pierce = 0,
				bounces = 0,
				knockback = 0,
				pull = { speed = 15, durationSeconds = 0.8 },
				allyHitChance = 0.2,
			},
			count = 1,
			spread = 0,
			recoil = 0,
		},
		maxAmmo = 3,
		reloadSeconds = 1.3,
		fireIntervalSeconds = 0.45,
		superChargeDamage = 2300,
		provisional = false,
	}

	-- Robô Liquidificador: lunges with a hit in a wide arc; the super spins it, dragging and hurting
	-- whoever is near, and leaves it
	-- dizzy afterwards.
	local BLENDER_BOT = {
		attack = {
			type = "melee",
			kind = "blender-slash",
			range = 2.3,
			arc = 2.0,
			damage = 1070,
			knockback = 4,
			lunge = 3,
		},
		super = {
			type = "spin",
			kind = "blender-spin",
			seconds = 3,
			radius = 2.4,
			damagePerSecond = 1050,
			pullSpeed = 2.5,
			speedMultiplier = 1.2,
			dizzySeconds = 1,
		},
		maxAmmo = 3,
		reloadSeconds = 1.2,
		fireIntervalSeconds = 0.5,
		superChargeDamage = 2900,
		provisional = false,
	}

	-- Simple shot used by characters whose real kit is not implemented yet.
	local function provisionalKit(range)
		local projectile = {
			kind = "generic",
			speed = 16,
			radius = 0.25,
			damage = 450,
			range = range,
			pierce = 0,
			bounces = 0,
			knockback = 2,
		}
		local superProjectile = table.clone(projectile)
		superProjectile.damage = 500
		superProjectile.knockback = 5
		return {
			attack = { type = "projectile", projectile = projectile, count = 1, spread = 0, recoil = 0 },
			super = {
				type = "projectile",
				projectile = superProjectile,
				count = 5,
				spread = 0.7,
				recoil = 0,
			},
			maxAmmo = 3,
			reloadSeconds = 1.5,
			fireIntervalSeconds = 0.5,
			superChargeDamage = 2500,
			provisional = true,
		}
	end

	-- Pimenta Lança-Chamas: a short fan of flames that go through everyone, and a bottle of hot sauce
	-- that leaves the ground burning. The sneeze of the super throws her back.
	local PEPPER_FLAMER = {
		attack = {
			type = "projectile",
			projectile = { kind = "pepper-flame", speed = 14, radius = 0.36, damage = 315, range = 5, pierce = 3, bounces = 0, knockback = 0 },
			count = 3,
			spread = 0.4,
			recoil = 0,
		},
		super = {
			type = "projectile",
			projectile = {
				kind = "pepper-bottle",
				speed = 13,
				radius = 0.4,
				damage = 0,
				range = 7,
				pierce = 0,
				bounces = 0,
				knockback = 0,
				lob = true,
				explosion = { radius = 2.4, damage = 500, knockback = 3 },
				zone = { kind = "pepper-fire", radius = 2.4, durationSeconds = 5, slow = 0, damagePerSecond = 450 },
			},
			count = 1,
			spread = 0,
			recoil = 8,
		},
		maxAmmo = 3,
		reloadSeconds = 1.15,
		fireIntervalSeconds = 0.4,
		superChargeDamage = 3000,
		provisional = false,
	}

	-- Alho Curandeiro: lobs cloves that hurt enemies and heal allies where they land; the super is
	-- garlic breath all around him, pushing enemies away and healing friends (and himself).
	local GARLIC_HEALER = {
		attack = {
			type = "projectile",
			projectile = {
				kind = "garlic-clove",
				speed = 13,
				radius = 0.35,
				damage = 0,
				range = 6.5,
				pierce = 0,
				bounces = 0,
				knockback = 0,
				lob = true,
				explosion = { radius = 1.9, damage = 610, knockback = 2, heal = 350 },
			},
			count = 1,
			spread = 0,
			recoil = 0,
		},
		super = {
			type = "spin",
			kind = "garlic-breath",
			seconds = 2.5,
			radius = 3.2,
			damagePerSecond = 350,
			pullSpeed = -7,
			healPerSecond = 400,
			speedMultiplier = 1.1,
			dizzySeconds = 0,
		},
		maxAmmo = 3,
		reloadSeconds = 1.5,
		fireIntervalSeconds = 0.5,
		superChargeDamage = 3000,
		provisional = false,
	}

	-- Cebola Ninja: the fastest and one of the frailest. Quick slashes up close; the super is a long
	-- dash that cuts through everyone on the way and ends in a cloud of tears (enemies inside are
	-- slowed) with the ninja cloaked, to finish someone off or to run away.
	local ONION_NINJA = {
		attack = {
			type = "melee",
			kind = "onion-slash",
			range = 1.7,
			arc = 1.7,
			damage = 730,
			knockback = 2,
			lunge = 12,
		},
		super = {
			type = "dash",
			kind = "onion-vanish",
			distance = 6,
			aimedDistance = true,
			speed = 24,
			contactRadius = 0.3,
			contactDamage = 900,
			contactKnockback = 0,
			bounces = 0,
			endOnContact = false,
			endZone = { kind = "onion-tears", radius = 2.5, durationSeconds = 4, slow = 0.45 },
			cloakSeconds = 3,
		},
		maxAmmo = 3,
		reloadSeconds = 0.8,
		fireIntervalSeconds = 0.3,
		superChargeDamage = 2250,
		provisional = false,
	}

	local function cloneBolt(damage)
		return {
			type = "projectile",
			projectile = { kind = "clone-bolt", speed = 17, radius = 0.22, damage = damage, range = 6.5, pierce = 0, bounces = 0, knockback = 1 },
			count = 2,
			spread = 0.14,
			recoil = 0,
		}
	end

	-- ET Clonador: two bolts side by side; the super leaves a clone that looks just like him, shoots
	-- (weakly) at whoever is near and blows up when it is knocked out or its time is up.
	local ET_CLONER = {
		attack = cloneBolt(410),
		super = {
			type = "summon",
			kind = "clone-summon",
			unit = "et-clone",
			range = 3,
			lifeSeconds = 8,
			deathExplosion = { kind = "clone-pop", radius = 2.3, damage = 750, knockback = 6 },
		},
		maxAmmo = 3,
		reloadSeconds = 1.3,
		fireIntervalSeconds = 0.4,
		superChargeDamage = 2900,
		provisional = false,
	}

	-- The clone fires the same bolts as its owner, much weaker, and never has a super.
	local ET_CLONE = {
		attack = cloneBolt(130),
		super = cloneBolt(130),
		maxAmmo = 3,
		reloadSeconds = 1.3,
		fireIntervalSeconds = 0.4,
		superChargeDamage = math.huge,
		provisional = false,
	}

	-- ET Cientista: a thin ray that goes through the first enemy; the super is a fat slow beam that
	-- goes through everyone and shrinks them: they hit much softer for a while, but are smaller and
	-- run faster.
	local ET_SCIENTIST = {
		attack = {
			type = "projectile",
			projectile = { kind = "science-ray", speed = 22, radius = 0.24, damage = 650, range = 7.5, pierce = 1, bounces = 0, knockback = 1 },
			count = 1,
			spread = 0,
			recoil = 0,
		},
		super = {
			type = "projectile",
			projectile = {
				kind = "shrink-beam",
				speed = 13,
				radius = 0.7,
				damage = 600,
				range = 8.5,
				pierce = 99,
				bounces = 0,
				knockback = 0,
				status = { kind = "shrink", seconds = 4, damageFactor = 0.5, scale = 0.65, speedFactor = 1.15 },
			},
			count = 1,
			spread = 0,
			recoil = 3,
		},
		maxAmmo = 3,
		reloadSeconds = 1.1,
		fireIntervalSeconds = 0.45,
		superChargeDamage = 2700,
		provisional = false,
	}

	local function toast(damage, range, bounces, count)
		return {
			type = "projectile",
			projectile = { kind = "toast", speed = 16, radius = 0.26, damage = damage, range = range, pierce = 0, bounces = bounces, knockback = 1.5 },
			count = count,
			spread = if count > 1 then 0.2 else 0,
			recoil = 0,
		}
	end

	-- Robô Torradeira: pops two toasts that ricochet off walls and obstacles; the super sets a guard
	-- toaster on the ground, a turret that shoots whoever comes near for a while.
	-- The projectile and unit ids ("toast", "toast-turret") stay from the toaster days.
	local TOASTER_BOT = {
		attack = toast(320, 8.5, 2, 2),
		super = {
			type = "summon",
			kind = "turret-summon",
			unit = "toast-turret",
			range = 2.5,
			lifeSeconds = 10,
			deathExplosion = { kind = "turret-pop", radius = 1.8, damage = 350, knockback = 5 },
		},
		maxAmmo = 3,
		reloadSeconds = 1.2,
		fireIntervalSeconds = 0.5,
		superChargeDamage = 2700,
		provisional = false,
	}

	-- The guard nest (id "toast-turret"): one egg at a time, no ricochet, never a super.
	local TOAST_TURRET = {
		attack = toast(260, 6.5, 0, 1),
		super = toast(260, 6.5, 0, 1),
		maxAmmo = 1,
		reloadSeconds = 0.9,
		fireIntervalSeconds = 0.9,
		superChargeDamage = math.huge,
		provisional = false,
	}

	-- Robô Aspirador: a slow, heavy tank. Its nozzle drags whoever is in front toward it; the super
	-- spins the turbine: everyone near is pulled in and enemy shots inside are
	-- eaten (and heal it).
	local VACUUM_BOT = {
		attack = {
			type = "melee",
			kind = "vacuum-suck",
			range = 2.8,
			arc = 1.5,
			damage = 700,
			knockback = -3,
			lunge = 0,
		},
		super = {
			type = "spin",
			kind = "vacuum-turbo",
			seconds = 2.5,
			radius = 2.8,
			damagePerSecond = 430,
			pullSpeed = 3.5,
			absorbHeal = 100,
			speedMultiplier = 0.9,
			dizzySeconds = 0,
		},
		maxAmmo = 3,
		reloadSeconds = 1.3,
		fireIntervalSeconds = 0.5,
		superChargeDamage = 4200,
		provisional = false,
	}

	-- Robô Enfardadeira: spits hay bales that roll along the ground and shove the first enemy away;
	-- the super lets loose a giant hay roll that runs over everyone in its way until it hits a wall.
	-- The roll does not pick sides: it bowls teammates over too (no damage, just the shove).
	local BALER_BOT = {
		attack = {
			type = "projectile",
			projectile = { kind = "hay-bale", speed = 16, radius = 0.45, damage = 720, range = 8, pierce = 0, bounces = 0, knockback = 7 },
			count = 1,
			spread = 0,
			recoil = 0,
		},
		super = {
			type = "projectile",
			projectile = {
				kind = "hay-roll",
				speed = 11,
				radius = 1.1,
				damage = 900,
				range = 12,
				pierce = 99,
				bounces = 0,
				knockback = 10,
				allyHitChance = 1,
			},
			count = 1,
			spread = 0,
			recoil = 0,
		},
		maxAmmo = 3,
		reloadSeconds = 1.2,
		fireIntervalSeconds = 0.5,
		superChargeDamage = 2800,
		provisional = false,
	}

	-- Robô Irrigador: a fan of water jets that soak enemies (a little slower for a moment) and heal the
	-- allies they pass through; the super plants a spinning sprinkler that heals its side inside the
	-- rain and turns the ground to mud. The mud slows everyone, teammates included.
	local SPRINKLER_BOT = {
		attack = {
			type = "projectile",
			projectile = {
				kind = "water-jet",
				speed = 20,
				radius = 0.24,
				damage = 280,
				range = 6,
				pierce = 0,
				bounces = 0,
				knockback = 0.5,
				status = { kind = "soaked", seconds = 1.5, damageFactor = 1, scale = 1, speedFactor = 0.75 },
				allyHeal = 120,
			},
			count = 3,
			spread = 0.3,
			recoil = 0,
		},
		super = {
			type = "projectile",
			projectile = {
				kind = "sprinkler-head",
				speed = 13,
				radius = 0.35,
				damage = 0,
				range = 7,
				pierce = 0,
				bounces = 0,
				knockback = 0,
				lob = true,
				zone = { kind = "sprinkler-rain", radius = 3.2, durationSeconds = 6, slow = 0.35, healPerSecond = 380, slowsAllies = true },
			},
			count = 1,
			spread = 0,
			recoil = 0,
		},
		maxAmmo = 3,
		reloadSeconds = 1.2,
		fireIntervalSeconds = 0.45,
		superChargeDamage = 3000,
		provisional = false,
	}

	-- Robô Colheitadeira: the biggest machine. Its reel sweeps a wide arc in front and drags whoever it
	-- hits closer; the super drives forward carrying the enemies it meets and spits them all out in a
	-- cloud of straw that also throws teammates around.
	local HARVESTER_BOT = {
		attack = {
			type = "melee",
			kind = "harvester-reel",
			range = 2.6,
			arc = 2.1,
			damage = 830,
			knockback = -3,
			lunge = 0,
		},
		super = {
			type = "dash",
			kind = "harvester-sweep",
			distance = 7,
			aimedDistance = true,
			speed = 13,
			contactRadius = 0.3,
			contactDamage = 600,
			contactKnockback = 0,
			bounces = 0,
			endOnContact = false,
			carry = true,
			endExplosion = { radius = 2.5, damage = 550, knockback = 10, allyKnockback = 8 },
		},
		maxAmmo = 3,
		reloadSeconds = 1.4,
		fireIntervalSeconds = 0.5,
		superChargeDamage = 4000,
		provisional = false,
	}

	local function seedMine(count, spread)
		return {
			type = "projectile",
			projectile = {
				kind = "seed-mine",
				speed = 13,
				radius = 0.45,
				damage = 0,
				range = 7,
				pierce = 0,
				bounces = 0,
				knockback = 0,
				lob = true,
				explosion = { radius = 1.7, damage = 800, knockback = 6, allyKnockback = 6 },
				mine = { armSeconds = 0.5, lifeSeconds = 10, triggerRadius = 1.3, maxPerOwner = 6 },
			},
			count = count,
			spread = spread,
			recoil = 0,
		}
	end

	-- Robô Semeadeira: lobs seed mines that bury themselves, sprout after a moment and blow up when
	-- someone comes near; the super plants a whole field of them at once. A sprouted mine does not know
	-- whose team stepped on it: allies set it off too (only the shove, no damage).
	local SEEDER_BOT = {
		attack = seedMine(1, 0),
		super = seedMine(5, 1.22),
		maxAmmo = 3,
		reloadSeconds = 1.3,
		fireIntervalSeconds = 0.5,
		superChargeDamage = 2600,
		provisional = false,
	}

	local IMPLEMENTED = {
		["carrot-sniper"] = CARROT_SNIPER,
		["broccoli-tank"] = BROCCOLI_TANK,
		["tomato-kamikaze"] = TOMATO_KAMIKAZE,
		["corn-popper"] = CORN_POPPER,
		["et-abductor"] = ET_ABDUCTOR,
		["blender-bot"] = BLENDER_BOT,
		["pepper-flamer"] = PEPPER_FLAMER,
		["garlic-healer"] = GARLIC_HEALER,
		["onion-ninja"] = ONION_NINJA,
		["et-cloner"] = ET_CLONER,
		["et-scientist"] = ET_SCIENTIST,
		["toaster-bot"] = TOASTER_BOT,
		["vacuum-bot"] = VACUUM_BOT,
		["baler-bot"] = BALER_BOT,
		["sprinkler-bot"] = SPRINKLER_BOT,
		["harvester-bot"] = HARVESTER_BOT,
		["seeder-bot"] = SEEDER_BOT,
	}

	-- Colheita units. Their super never charges.
	local NEVER = 1e12
	local SPROUT = {
		attack = { type = "melee", kind = "sprout-bite", range = 1, arc = 1.8, damage = 160, knockback = 1, lunge = 0 },
		super = { type = "melee", kind = "sprout-bite", range = 1, arc = 1.8, damage = 160, knockback = 1, lunge = 0 },
		maxAmmo = 1,
		reloadSeconds = 1.1,
		fireIntervalSeconds = 1.1,
		superChargeDamage = NEVER,
		provisional = false,
	}
	local function structureShot(range, damage)
		local shot = {
			type = "projectile",
			projectile = { kind = "scarecrow-seed", speed = 20, radius = 0.25, damage = damage, range = range, pierce = 0, bounces = 0, knockback = 2 },
			count = 1,
			spread = 0,
			recoil = 0,
		}
		return {
			attack = shot,
			super = shot,
			maxAmmo = 1,
			reloadSeconds = 1.2,
			fireIntervalSeconds = 1.2,
			superChargeDamage = NEVER,
			provisional = false,
		}
	end
	-- Jungle creatures: a bite in front, or (the Queen) a slam all around her.
	local function creature(kind, range, arc, damage, knockback, interval)
		local hit = { type = "melee", kind = kind, range = range, arc = arc, damage = damage, knockback = knockback, lunge = 0 }
		return {
			attack = hit,
			super = hit,
			maxAmmo = 1,
			reloadSeconds = interval,
			fireIntervalSeconds = interval,
			superChargeDamage = NEVER,
			provisional = false,
		}
	end
	local UNIT_KITS = {
		sprout = SPROUT,
		scarecrow = structureShot(8, 600),
		["mother-plant"] = structureShot(7, 450),
		worm = creature("worm-bite", 1, 1.8, 220, 1, 1.2),
		crow = creature("crow-peck", 1.2, 1.6, 170, 1.5, 0.8),
		["slug-queen"] = creature("queen-slam", 2.4, math.pi * 2, 650, 7, 1.6),
		["et-clone"] = ET_CLONE,
		["toast-turret"] = TOAST_TURRET,
	}

	local KITS = {}
	for _, id in S.CHARACTER_IDS do
		KITS[id] = IMPLEMENTED[id] or provisionalKit(S.CHARACTERS[id].range)
	end
	for id, kit in UNIT_KITS do
		KITS[id] = kit
	end
	S.KITS = KITS
end
