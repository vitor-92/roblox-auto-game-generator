--!nocheck
-- Port of packages/client/src/models/parts.ts: reusable face and body pieces.
return function(G)
	local P = {}
	local WHITE = 0xffffff
	local BLACK = G.PALETTE.outline

	-- Cartoon eye: white ball with a pupil, flattened toward the face.
	function P.eye(size, options)
		options = options or {}
		local white = G.part(G.sphere(size), options.iris or WHITE)
		white.scale.z = 0.65
		if options.squint then
			white.scale.y = 0.55
		end
		local pupil = G.part(G.sphere(size * (options.pupilScale or 0.48)), BLACK)
		pupil.position:set(0, -size * 0.05, size * 0.82)
		white:add(pupil)
		return white
	end

	-- Thick angled brow.
	function P.brow(width, tilt)
		local m = G.part(G.box(width, width * 0.22, 0.06), BLACK)
		m.rotation.z = tilt
		return m
	end

	-- Row of teeth: white bar with dark gaps.
	function P.teeth(width, height, gaps)
		local g = G.group()
		g:add(G.part(G.box(width, height, 0.07), WHITE))
		for i = 1, gaps do
			local gap = G.part(G.box(0.012, height, 0.08), BLACK)
			gap.position.x = -width / 2 + (width * i) / (gaps + 1)
			g:add(gap)
		end
		return g
	end

	-- Cylinder between two points (limbs, straps, hoses).
	function P.limb(from, to, radius, color)
		local dir = G.v3():subVectors(to, from)
		local m = G.part(G.cylinder(radius, radius, dir:length(), 6), color)
		m.position:copy(from):addScaledVector(dir, 0.5)
		m:setRotationFromUnitVectors(G.v3(0, 1, 0), dir:normalize())
		return m
	end

	-- Chunky boot with the toe pointing +Z.
	function P.boot(color, size)
		size = size or 1
		return G.part(G.box(0.24 * size, 0.18 * size, 0.36 * size), color, { flat = true })
	end

	-- Leg group pivoting at the hip; foot on y = -hipHeight.
	function P.leg(hipHeight, radius, color, bootColor, bootSize)
		bootSize = bootSize or 1
		local g = G.group()
		local shin = G.part(G.cylinder(radius, radius * 0.9, hipHeight - 0.12, 6), color)
		shin.position.y = -(hipHeight - 0.12) / 2
		g:add(shin)
		local b = P.boot(bootColor, bootSize)
		b.position:set(0, -hipHeight + 0.09 * bootSize, 0.05)
		g:add(b)
		return g
	end

	-- Ring of little stars that orbit a head while dizzy.
	function P.dizzyStars(radius)
		local g = G.group()
		for i = 0, 3 do
			local star = G.part(G.octahedron(0.09), G.PALETTE.superGold, { flat = true })
			local a = (i / 4) * math.pi * 2
			star.position:set(math.cos(a) * radius, 0, math.sin(a) * radius)
			g:add(star)
		end
		g.visible = false
		return g
	end

	-- A coil spring standing on y = 0, `height` tall (TubeGeometry along a helix). One Part per step:
	-- TS samples 9 steps per turn; 6 here (a hexagonal helix reads the same at game size).
	function P.coilGeometry(radius, height, turns, wire)
		local segments = math.max(3, math.floor(turns * 6 + 0.5))
		local points = {}
		for i = 0, segments do
			local t = i / segments
			local angle = t * turns * math.pi * 2
			points[i + 1] = G.v3(math.cos(angle) * radius, t * height, math.sin(angle) * radius)
		end
		return G.tube(points, wire)
	end

	----------------------------------------------------------------------------
	-- Blocky toy kit (docs/ART-STYLE.md): chunky boxes, flat saturated colors.
	-- Every piece faces +Z (the model's front) and is built at the size asked for,
	-- so the hero file only places and colors it.
	----------------------------------------------------------------------------

	-- Box from point `from` to point `to` (thick limbs, straps across the chest, struts).
	-- `width` runs along X and `depth` along Z before the box is turned onto the line,
	-- so a strap drawn in the XY plane stays flat against a front face.
	function P.blockLimb(from, to, width, depth, color, options)
		local dir = G.v3():subVectors(to, from)
		local m = G.part(G.box(width, dir:length(), depth or width), color, options or { flat = true })
		m.position:copy(from):addScaledVector(dir, 0.5)
		m:setRotationFromUnitVectors(G.v3(0, 1, 0), dir:normalize())
		return m
	end

	-- Cube fist / mitten, centered on its origin.
	function P.blockHand(size, color)
		return G.part(G.box(size, size * 0.92, size * 1.05), color, { flat = true })
	end

	-- Chunky boot with the sole on y = 0 and the toe pointing +Z (it pokes 12% forward).
	-- `soleColor` adds a darker band at the bottom (one more part).
	function P.blockBoot(width, height, length, color, soleColor)
		local g = G.group()
		local upper = G.part(G.box(width, height, length), color, { flat = true })
		upper.position:set(0, height / 2, length * 0.12)
		g:add(upper)
		if soleColor then
			local sole = G.part(G.box(width * 1.06, height * 0.3, length * 1.06), soleColor, { flat = true })
			sole.position:set(0, height * 0.15, length * 0.12)
			g:add(sole)
		end
		return g
	end

	-- Leg group pivoting at the hip; the boot sole lands on y = -hipHeight.
	-- opts: name, depth, bootWidth, bootHeight, bootLength, soleColor, cuffColor (a band at the knee).
	function P.blockLeg(hipHeight, width, color, bootColor, opts)
		opts = opts or {}
		local bootHeight = opts.bootHeight or width * 0.8
		local g = G.group(opts.name)
		local length = hipHeight - bootHeight * 0.6
		local leg = G.part(G.box(width, length, opts.depth or width), color, { flat = true })
		leg.position.y = -length / 2
		g:add(leg)
		if opts.cuffColor then
			local cuff = G.part(G.box(width * 1.15, length * 0.22, (opts.depth or width) * 1.15), opts.cuffColor, { flat = true })
			cuff.position.y = -length * 0.5
			g:add(cuff)
		end
		local boot = P.blockBoot(opts.bootWidth or width * 1.2, bootHeight, opts.bootLength or width * 1.6, bootColor, opts.soleColor)
		boot.position.y = -hipHeight
		g:add(boot)
		return g
	end

	-- Arm group pivoting at the shoulder, hanging down -Y: a thick box and a cube fist.
	-- opts: name, cuffColor (gauntlet / glove cuff over the forearm). Returns the group and the hand.
	function P.blockArm(length, thickness, color, handColor, handSize, opts)
		opts = opts or {}
		local g = G.group(opts.name)
		local arm = G.part(G.box(thickness, length, thickness), color, { flat = true })
		arm.position.y = -length / 2
		g:add(arm)
		if opts.cuffColor then
			local cuff = G.part(G.box(thickness * 1.22, length * 0.4, thickness * 1.22), opts.cuffColor, { flat = true })
			cuff.position.y = -length * 0.78
			g:add(cuff)
		end
		local hand = P.blockHand(handSize, handColor)
		hand.position.y = -length - handSize * 0.3
		g:add(hand)
		return g, hand
	end

	-- Tapered blocky leaf pointing up +Y from its base (2 parts): leaf tufts, stems, feathers.
	function P.blockLeaf(width, length, color, thickness)
		thickness = thickness or width * 0.4
		local g = G.group()
		local base = G.part(G.box(width, length * 0.58, thickness), color, { flat = true })
		base.position.y = length * 0.29
		local tip = G.part(G.box(width * 0.62, length * 0.5, thickness * 0.9), color, { flat = true })
		tip.position.y = length * 0.75
		g:add(base, tip)
		return g
	end

	-- Cartoon face for a flat front: origin at the face center, on the surface (z = 0), parts
	-- sticking out toward +Z. Box eyes with a black pupil and a glint, thick angry brows, a mouth.
	-- opts: width (eye spacing, center to center; default 0.34), eye (eye width; default 0.17),
	--   mood ("angry" | "happy"), mouth ("smirk" | "grin" | "open" | "none"), mouthY (default -0.22),
	--   browTilt (default 0.35), look (pupil x shift toward the center, default 0.2 of the eye).
	-- Named nodes: "eye-left" (-X), "eye-right" (+X), "brow-left", "brow" (the right one), "mouth".
	function P.faceKit(opts)
		opts = opts or {}
		local g = G.group("face")
		local spacing = (opts.width or 0.34) / 2
		local w = opts.eye or 0.17
		local h = w * 0.9
		local tilt = opts.browTilt or 0.35
		local look = opts.look or 0.2
		for _, side in { -1, 1 } do
			local eye = G.part(G.box(w, h, 0.05), WHITE, { flat = true })
			eye.name = if side < 0 then "eye-left" else "eye-right"
			eye.position:set(side * spacing, 0, 0.025)
			local pupil = G.part(G.box(w * 0.5, h * 0.62, 0.03), BLACK, { flat = true })
			pupil.position:set(-side * w * look, -h * 0.08, 0.025)
			local glint = G.part(G.box(w * 0.16, w * 0.16, 0.02), WHITE)
			glint.position:set(w * 0.1, h * 0.12, 0.02)
			pupil:add(glint)
			eye:add(pupil)
			g:add(eye)
			local brow = G.part(G.box(w * 1.35, w * 0.32, 0.07), BLACK, { flat = true })
			brow.name = if side < 0 then "brow-left" else "brow"
			if opts.mood == "happy" then
				brow.position:set(side * spacing, h * 0.85, 0.04)
				brow.rotation.z = -side * tilt * 0.5
			else
				-- Angry V: the inner ends dip toward the nose and bite into the top of the eye.
				brow.position:set(side * spacing, h * 0.62, 0.05)
				brow.rotation.z = side * tilt
			end
			g:add(brow)
		end
		local style = opts.mouth or "smirk"
		local mouthY = opts.mouthY or -0.22
		local span = spacing * 2
		if style == "smirk" then
			-- One-sided grin: a dark bar that lifts on the right.
			local mouth = G.part(G.box(span * 0.62, w * 0.22, 0.04), BLACK, { flat = true })
			mouth.name = "mouth"
			mouth.position:set(span * 0.05, mouthY, 0.02)
			mouth.rotation.z = 0.16
			local corner = G.part(G.box(w * 0.22, w * 0.36, 0.04), BLACK, { flat = true })
			corner.position:set(span * 0.3, w * 0.08, 0)
			mouth:add(corner)
			g:add(mouth)
		elseif style == "grin" or style == "open" then
			local mh = if style == "open" then w * 0.95 else w * 0.62
			local mouth = G.part(G.box(span * 0.78, mh, 0.04), BLACK, { flat = true })
			mouth.name = "mouth"
			mouth.position:set(0, mouthY, 0.02)
			local teeth = G.part(G.box(span * 0.66, mh * 0.3, 0.02), WHITE, { flat = true })
			teeth.position:set(0, mh * 0.28, 0.02)
			mouth:add(teeth)
			if style == "open" then
				local tongue = G.part(G.box(span * 0.4, mh * 0.34, 0.02), 0xe5737a, { flat = true })
				tongue.position:set(span * 0.05, -mh * 0.26, 0.02)
				mouth:add(tongue)
			end
			g:add(mouth)
		end
		return g
	end

	-- Strap band around a box head with two goggles resting on it, on the forehead.
	-- Origin at the head's center at band height; the lenses sit on the front (z = depth / 2).
	-- opts: width, depth (the head box), band (band height, default 0.13), lens (lens size, default 0.22),
	--   spacing (lens centers, default 0.36), strapColor, frameColor, lensColor, tilt (lenses look up, default 0.3).
	-- Returns the band (named "headband") and the goggles group (named "goggles", child of nothing:
	-- add both), so skins can hide the goggles and keep or recolor the band.
	function P.goggles(opts)
		local width, depth = opts.width, opts.depth
		local band = opts.band or 0.13
		local size = opts.lens or 0.22
		local spacing = (opts.spacing or 0.36) / 2
		local headband = G.part(G.box(width + 0.04, band, depth + 0.04), opts.strapColor, { flat = true })
		headband.name = "headband"
		local goggles = G.group("goggles")
		goggles.position.z = depth / 2 + 0.02
		goggles.rotation.x = -(opts.tilt or 0.3)
		for _, side in { -1, 1 } do
			local frame = G.part(G.box(size, size * 0.86, 0.12), opts.frameColor, { flat = true })
			frame.position:set(side * spacing, size * 0.12, 0.06)
			local glass = G.part(G.box(size * 0.7, size * 0.58, 0.04), opts.lensColor, { flat = true })
			glass.position.z = 0.06
			local glint = G.part(G.box(size * 0.16, size * 0.3, 0.02), WHITE)
			glint.position:set(-size * 0.18, size * 0.06, 0.03)
			glint.rotation.z = -0.5
			glass:add(glint)
			frame:add(glass)
			goggles:add(frame)
		end
		local bridge = G.part(G.box(spacing * 0.8, size * 0.2, 0.08), opts.frameColor, { flat = true })
		bridge.position:set(0, size * 0.12, 0.05)
		goggles:add(bridge)
		return headband, goggles
	end

	-- Belt around a box body with a buckle and pouches on the front. Origin at the belt's center.
	-- opts: buckleColor, pouchColor, flapColor, pouches (list of x positions on the front, default {}),
	--   pouchSize (default 0.16).
	function P.belt(width, depth, height, color, opts)
		opts = opts or {}
		local g = G.group("belt")
		g:add(G.part(G.box(width + 0.05, height, depth + 0.05), color, { flat = true }))
		if opts.buckleColor then
			local buckle = G.part(G.box(height * 1.1, height * 0.9, 0.05), opts.buckleColor, { flat = true })
			buckle.position.z = depth / 2 + 0.04
			g:add(buckle)
		end
		local s = opts.pouchSize or 0.16
		for _, x in opts.pouches or {} do
			local pouch = G.part(G.box(s, s * 1.05, s * 0.6), opts.pouchColor or color, { flat = true })
			pouch.position:set(x, -height * 0.25, depth / 2 + s * 0.3)
			g:add(pouch)
			if opts.flapColor then
				local flap = G.part(G.box(s * 1.08, s * 0.38, s * 0.66), opts.flapColor, { flat = true })
				flap.position.y = s * 0.36
				pouch:add(flap)
			end
		end
		return g
	end

	-- Heraldic badge facing +Z: a rim, a pointed fill and a little leaf emblem (6 parts).
	function P.shieldBadge(size, color, rimColor, emblemColor)
		local g = G.group("badge")
		local function layer(scale, c, z)
			local top = G.part(G.box(size * scale, size * 0.62 * scale, 0.04), c, { flat = true })
			top.position:set(0, size * 0.12, z)
			local point = G.part(G.box(size * 0.55 * scale, size * 0.55 * scale, 0.04), c, { flat = true })
			point.position:set(0, -size * 0.14, z)
			point.rotation.z = math.pi / 4
			g:add(top, point)
		end
		layer(1, rimColor, 0)
		layer(0.78, color, 0.02)
		for _, side in { -1, 1 } do
			local leaf = G.part(G.box(size * 0.13, size * 0.34, 0.03), emblemColor, { flat = true })
			leaf.position:set(side * size * 0.07, size * 0.04, 0.045)
			leaf.rotation.z = -side * 0.5
			g:add(leaf)
		end
		return g
	end

	-- Big leaf shield facing +Z, centered: a stepped oval with a darker rim and pale veins.
	-- `height` is the full height; it is 0.62 of that wide. About 16 parts.
	function P.leafShield(height, color, rimColor, veinColor)
		local g = G.group("shield")
		local rows = { 0.42, 0.8, 1, 0.86, 0.5 }
		local rowH = height / #rows
		local width = height * 0.62
		for i, k in rows do
			local y = height / 2 - rowH * (i - 0.5)
			local rim = G.part(G.box(width * k + 0.08, rowH + 0.02, 0.08), rimColor, { flat = true })
			rim.position:set(0, y, -0.03)
			local fill = G.part(G.box(width * k, rowH + 0.01, 0.08), color, { flat = true })
			fill.position:set(0, y, 0.01)
			g:add(rim, fill)
		end
		local rib = G.part(G.box(0.06, height * 0.84, 0.03), veinColor, { flat = true })
		rib.position:set(0, -height * 0.04, 0.06)
		g:add(rib)
		for i, y in { 0.2, -0.02, -0.24 } do
			local len = width * (if i == 2 then 0.36 else 0.3)
			for _, side in { -1, 1 } do
				local vein = G.part(G.box(len, 0.045, 0.03), veinColor, { flat = true })
				vein.position:set(side * len * 0.42, height * y + len * 0.2, 0.06)
				vein.rotation.z = side * 0.55
				g:add(vein)
			end
		end
		return g
	end

	return P
end
