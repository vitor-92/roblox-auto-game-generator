--!nocheck
-- Port of packages/client/src/models/vacuum-bot.ts
--
-- Robô Aspirador: an old drum vacuum cleaner, fat and greedy, who thinks everything is dirt,
-- enemies included. A barrel on wheels with two headlights for eyes (one bigger), a thick
-- corrugated hose that leaves the back, arcs over one shoulder and ends in a wide nozzle in front:
-- his mouth, with bristles for teeth. A patched cloth dust bag bulges behind, and its tied end wags
-- like a tail. The top of the lid is left free (hats sit there).
--
-- His attack lunges the nozzle and gulps (the bag puffs up); the super (`spinning`) spins him
-- whole, whips the hose around and draws a whirlwind of dust on the ground as wide as it reaches.
--
-- Named parts (skins hang on them): body, torso, drum, stripes, lid, cap, vents, plate, eye-left, eye-right,
-- visor, wheel-left, wheel-right, caster, bag-mount, bag (it puffs and shakes), sack, bag-patches,
-- bag-tail (it wags; +Y points out of the sack), bag-knot, socket, hose, hose-tape, nozzle,
-- nozzle-head, jaw, jaw-lower, vortex.
--
-- Callable table: `require(script)(G, P)` builds the model; the fields are the TS exports (colors,
-- dimensions and the surface helpers, which take G first) for Skins/vacuum-bot.luau.
--
-- Approximations (Scene3 has no lathe/custom meshes): the 14-sided dented drum and lid are round
-- stacks of cylinders, so the surface helpers place things on a round wall (no dents, no flat
-- sides); the corrugated hose is a chain of cylinders with fatter rib segments; the tapered jaws are
-- stepped slabs; the whirlwind's spiral ribbons are chains of flat boxes. Unlit materials: the rim
-- of the whirlwind is neon, the fill, arms and dust balls plain see-through.

local M = {}

local PALETTE = {
	superGold = 0xffb300,
	robotSteel = 0xb0bec5,
	cream = 0xfff3d6,
}

-- Each logical part has its own hex, so a skin can repaint one without touching the others.
local DRUM = 0x607d8b
local LID = 0x78909c
local CAP = 0x455a64
local VENT = 0x2f3c43
local STRIPE = PALETTE.superGold
local PLATE = 0x90a4ae
local BOLT = PALETTE.robotSteel
local HOUSING = 0xa7b6bd
local EYE = 0xfff3b0
local VISOR = 0x546e7a
local TIRE = 0x37474f
local HUB = 0xf9a825
local HOSE = 0x39464d
local HOSE_RIB = 0x7d929c
local CUFF = 0xffa000
local TAPE = 0xd7dde0
local NOZZLE = 0x9fb0b8
local LIP = 0xffb74d
local MOUTH = 0x263238
local BRISTLE = PALETTE.cream
local BAG = 0xc8ad7f
local CLAMP = 0x8799a2
local KNOT = 0xb89a68
local TWINE = 0x5d4037
local PATCH_A = 0x7e9a6a
local PATCH_B = 0xb5654a
local STITCH = 0x4e342e
local VORTEX_FILL = 0xcfd8dc
local VORTEX_ARM = 0xf4f7f8
local VORTEX_RIM = 0xffca4f
local VORTEX_SPECK = 0xd8c9a8

-- The colors of the original model, by part (skins repaint them: Skins/vacuum-bot.luau).
M.VACUUM_COLORS = {
	drum = DRUM,
	lid = LID,
	cap = CAP,
	vent = VENT,
	stripe = STRIPE,
	plate = PLATE,
	bolt = BOLT,
	housing = HOUSING,
	eye = EYE,
	visor = VISOR,
	tire = TIRE,
	hub = HUB,
	hose = HOSE,
	hoseRib = HOSE_RIB,
	cuff = CUFF,
	tape = TAPE,
	nozzle = NOZZLE,
	lip = LIP,
	mouth = MOUTH,
	bristle = BRISTLE,
	bag = BAG,
	clamp = CLAMP,
	knot = KNOT,
	twine = TWINE,
	patchA = PATCH_A,
	patchB = PATCH_B,
	stitch = STITCH,
	vortexFill = VORTEX_FILL,
	vortexArm = VORTEX_ARM,
	vortexRim = VORTEX_RIM,
	vortexSpeck = VORTEX_SPECK,
}

local TURN = math.pi * 2

-- Radius of the turbo's whirlwind, the same as the super's radius in the sim (kits).
local TURBO_RADIUS = 2.8

-- The drum's wall, in the 'torso' group (wheels on y = 0): a fat barrel with `sides` flat sides.
M.VACUUM_DRUM = { radius = 0.7, bottom = 0.3, top = 1.2, sides = 14 }
-- The warning hoops around the drum (round, a little proud of the wall): the low one and the lid's rim.
M.VACUUM_HOOPS = {
	{ bottom = 0.5, top = 0.63, radius = 0.74 },
	{ bottom = 1.2, top = 1.33, radius = 0.765 },
}
-- The lid is a low dome from the rim up to the motor cap; this is its widest sloping band: {radius, height}.
M.VACUUM_LID_SLOPE = { from = { 0.66, 1.4 }, to = { 0.52, 1.52 } }
-- The cloth sack, in the 'bag' group (whose origin is where it plugs into the back of the drum): an ellipsoid.
M.VACUUM_BAG = { center = { 0, 0.07, -0.34 }, size = { 0.5, 0.5, 0.4 } }

-- How much the stepped cylinders of the lid can stick out of its true slope: things placed on it
-- are lifted by this much more so they are not buried.
local LID_STEP = 0.02

-- Point on the drum's wall (in the 'torso' group) at height `y`, `azimuth` radians around it
-- (0 = front, positive = toward +X, the hose's side), `lift` away from it.
-- (TS dents the wall and gives it flat sides; the Scene3 drum is a plain round cylinder.)
function M.vacuumDrumSurface(G, azimuth, y, lift)
	local r = M.VACUUM_DRUM.radius + (lift or 0)
	return G.v3(math.sin(azimuth) * r, y, math.cos(azimuth) * r)
end

-- Point on the sloping band of the lid (in the 'torso' group) and the direction it faces: `azimuth`
-- around it, `along` from 0 (the low, wide edge) to 1 (the high one), `lift` away from it.
function M.vacuumLidSurface(G, azimuth, along, lift)
	local from, to = M.VACUUM_LID_SLOPE.from, M.VACUUM_LID_SLOPE.to
	local r = from[1] + (to[1] - from[1]) * along
	local dx, dy = to[1] - from[1], to[2] - from[2]
	local slope = math.sqrt(dx * dx + dy * dy)
	local out = dy / slope
	local normal = G.v3(math.sin(azimuth) * out, (from[1] - to[1]) / slope, math.cos(azimuth) * out)
	local at = G.v3(math.sin(azimuth) * r, from[2] + dy * along, math.cos(azimuth) * r):addScaledVector(normal, (lift or 0) + LID_STEP)
	return { at = at, normal = normal }
end

-- Point on the sack (in the 'bag' group) and the direction it faces: `azimuth` around it (0 = front,
-- which is inside the drum; π = the back) and `elevation` up from its middle, `lift` away from it.
function M.vacuumBagSurface(G, azimuth, elevation, lift)
	local c, s = M.VACUUM_BAG.center, M.VACUUM_BAG.size
	local x = math.sin(azimuth) * math.cos(elevation)
	local y = math.sin(elevation)
	local z = math.cos(azimuth) * math.cos(elevation)
	local normal = G.v3(x / s[1], y / s[2], z / s[3]):normalize()
	local at = G.v3(c[1] + x * s[1], c[2] + y * s[2], c[3] + z * s[3]):addScaledVector(normal, lift or 0)
	return { at = at, normal = normal }
end

-- Moves every piece of a geometry by a CFrame (Matrix4 / quaternion application).
function M.applyCFrame(geo, cf)
	for _, p in geo.pieces do
		p.cf = cf * p.cf
	end
	return geo
end

-- Solid of revolution through {radius, height} points: a stack of (tapered) cylinders, one per
-- sloping stretch of the profile (flat stretches are covered by the solid ones).
function M.lathe(G, profile)
	local geos = {}
	for i = 1, #profile - 1 do
		local a, b = profile[i], profile[i + 1]
		local dy = b[2] - a[2]
		if math.abs(dy) > 1e-3 then
			local lo, hi = a, b
			if dy < 0 then
				lo, hi = b, a
			end
			table.insert(geos, G.cylinder(math.max(hi[1], 0.005), math.max(lo[1], 0.005), math.abs(dy), 10):translate(0, (a[2] + b[2]) / 2, 0))
		end
	end
	return G.merge(table.unpack(geos))
end

local function create(G, P)
	local toaster = require(script.Parent["toaster-bot"])
	local UP = G.v3(0, 1, 0)
	local FRONT = G.v3(0, 0, 1)
	local applyCFrame = M.applyCFrame

	local function vec(v)
		return Vector3.new(v.x, v.y, v.z)
	end

	-- A part whose geometry was built in place: its origin goes to its middle (bounding box).
	local function centered(geo, color, options)
		local lo = Vector3.new(math.huge, math.huge, math.huge)
		local hi = -lo
		for _, p in geo.pieces do
			local h = p.size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local w = p.cf * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)
						lo = lo:Min(w)
						hi = hi:Max(w)
					end
				end
			end
		end
		local mid = (lo + hi) / 2
		geo:translate(-mid.X, -mid.Y, -mid.Z)
		local mesh = G.part(geo, color, options)
		mesh.position:set(mid.X, mid.Y, mid.Z)
		return mesh
	end

	-- Half of the nozzle's mouth: a slab hinged at the back (z = 0), wider and thinner toward the
	-- front. It grows up from y = 0 (the upper jaw) or down from it (the lower one). Stepped slabs.
	local function jawGeometry(backWidth, frontWidth, depth, backHeight, frontHeight, down)
		local N = 4
		local geos = {}
		for i = 0, N - 1 do
			local z = (i + 0.5) / N
			local width = backWidth + (frontWidth - backWidth) * z
			local height = backHeight + (frontHeight - backHeight) * z
			table.insert(geos, G.box(width, height, depth / N * 1.02):translate(0, if down then -height / 2 else height / 2, z * depth))
		end
		return G.merge(table.unpack(geos))
	end

	-- A row of bristle teeth along the front of a jaw, pointing down (the upper row) or up.
	local function bristles(count, width, z, down)
		local geos = {}
		for i = 0, count - 1 do
			local x = if count > 1 then -width / 2 + (width * i) / (count - 1) else 0
			local tooth = G.cone(0.042, 0.085, 4)
			if down then
				tooth:rotateX(math.pi)
			end
			table.insert(geos, tooth:translate(x, if down then -0.04 else 0.04, z))
		end
		return G.merge(table.unpack(geos))
	end

	-- The whirlwind's arms: three flat ribbons spiralling out to the edge of the turbo's reach.
	-- (Two of the TS ribbon's 22 steps per box.)
	local function vortexArms()
		local STEPS = 22
		local geos = {}
		local function at(arm, s)
			local u = s / STEPS
			local angle = (arm / 3) * TURN + u * math.pi * 1.35
			local r = 0.8 + u * (TURBO_RADIUS - 1.0)
			local half = 0.03 + math.sin(u * math.pi) * 0.17
			return math.cos(angle) * r, -math.sin(angle) * r, half
		end
		for arm = 0, 2 do
			for s = 0, STEPS - 2, 2 do
				local x0, z0, h0 = at(arm, s)
				local x1, z1, h1 = at(arm, s + 2)
				local dx, dz = x1 - x0, z1 - z0
				local len = math.sqrt(dx * dx + dz * dz)
				local _, _, hm = at(arm, s + 1)
				local width = (h0 + h1 + 2 * hm) / 2
				table.insert(geos, G.box(width, 0.02, len * 1.05):rotateY(math.atan2(dx, dz)):translate((x0 + x1) / 2, 0, (z0 + z1) / 2))
			end
		end
		return G.merge(table.unpack(geos))
	end

	-- Where the hose plugs into the drum: the upper right of its back.
	local SOCKET = G.v3(0.6, 1.02, -0.36)
	-- The hose, from the socket: up and out, over the right shoulder (beside the lid, never over it:
	-- hats sit there), forward and down to the nozzle in front of the drum. In the 'hose' group.
	local hosePoints = {}
	for _, p in {
		{ 0.6, 1.02, -0.36 },
		{ 0.84, 1.3, -0.42 },
		{ 0.9, 1.53, -0.05 },
		{ 0.9, 1.4, 0.42 },
		{ 0.8, 0.98, 0.8 },
		{ 0.52, 0.56, 0.98 },
		{ 0.2, 0.4, 0.88 },
	} do
		table.insert(hosePoints, G.v3(p[1], p[2], p[3]):sub(SOCKET))
	end
	local HOSE_CURVE = toaster.catmullRom(G, hosePoints)
	local HOSE_SEGMENTS = 56
	local HOSE_POINTS = HOSE_CURVE.getSpacedPoints(HOSE_SEGMENTS) -- HOSE_POINTS[i + 1] is TS index i
	local HOSE_TANGENT0 = HOSE_CURVE.getTangentAt(0)

	-- A stretch of hose through these TS indices along it, `radius` thick.
	local function hoseShell(indices, radius)
		local pts = {}
		for _, i in indices do
			table.insert(pts, HOSE_POINTS[i + 1])
		end
		return G.tube(pts, radius)
	end

	local root = G.group("vacuum-bot")

	local body = G.group("body")
	root:add(body)

	-- Two fat wheels at the sides and a little caster in front.
	local wheels = {}
	for _, side in { -1, 1 } do
		local wheel = G.group(if side < 0 then "wheel-left" else "wheel-right")
		wheel.position:set(side * 0.67, 0.24, -0.08)
		local spin = G.group()
		-- The right one is bent on its axle, so it wobbles as it rolls.
		if side > 0 then
			spin.rotation.z = 0.13
		end
		local tire = G.part(G.cylinder(0.24, 0.24, 0.15, 10):rotateZ(math.pi / 2), TIRE, { flat = true })
		local hub = G.part(G.merge(G.cylinder(0.12, 0.12, 0.18, 8):rotateZ(math.pi / 2), G.box(0.2, 0.05, 0.3)), HUB, { flat = true })
		spin:add(tire, hub)
		wheel:add(spin)
		body:add(wheel)
		table.insert(wheels, wheel)
	end
	local caster = G.group("caster")
	caster.position:set(0, 0.2, 0.42)
	local fork = G.part(G.box(0.13, 0.12, 0.1), CLAMP, { flat = true })
	fork.position:set(0, -0.04, -0.03)
	local casterWheel = G.part(G.cylinder(0.1, 0.1, 0.08, 8):rotateZ(math.pi / 2), TIRE, { flat = true })
	casterWheel.position:set(0, -0.1, -0.06)
	caster:add(fork, casterWheel)
	body:add(caster)

	-- Everything above the wheels rocks together.
	local torso = G.group("torso")
	body:add(torso)

	-- The drum: a fat barrel (dented all around in TS).
	local R, DRUM_BOTTOM, DRUM_TOP = M.VACUUM_DRUM.radius, M.VACUUM_DRUM.bottom, M.VACUUM_DRUM.top
	local drum = centered(
		M.lathe(G, {
			{ 0.001, 0.16 },
			{ 0.55, 0.16 },
			{ R, DRUM_BOTTOM },
			{ R, 0.75 },
			{ R, DRUM_TOP },
			{ 0.001, DRUM_TOP },
		}),
		DRUM,
		{ flat = true, name = "drum" }
	)
	torso:add(drum)

	-- Amber warning hoops: one low on the drum, one for the lid's rim.
	local hoopGeos = {}
	for _, hoop in M.VACUUM_HOOPS do
		table.insert(
			hoopGeos,
			M.lathe(G, {
				{ hoop.radius - 0.08, hoop.bottom },
				{ hoop.radius, hoop.bottom },
				{ hoop.radius, hoop.top },
				{ hoop.radius - 0.08, hoop.top },
			})
		)
	end
	local stripes = centered(G.merge(table.unpack(hoopGeos)), STRIPE, { flat = true, name = "stripes" })
	torso:add(stripes)

	-- The lid: a low dome, and the motor's cap on top (the highest point: hats sit on it).
	local rim = M.VACUUM_HOOPS[2].top
	local lid = centered(
		M.lathe(G, {
			{ 0.71, rim - 0.01 },
			{ M.VACUUM_LID_SLOPE.from[1], M.VACUUM_LID_SLOPE.from[2] },
			{ M.VACUUM_LID_SLOPE.to[1], M.VACUUM_LID_SLOPE.to[2] },
			{ 0.37, 1.58 },
			{ 0.001, 1.58 },
		}),
		LID,
		{ flat = true, name = "lid" }
	)
	-- Rounded, and narrow enough to go inside a hat.
	local cap = centered(
		M.lathe(G, {
			{ 0.31, 1.55 },
			{ 0.28, 1.69 },
			{ 0.18, 1.78 },
			{ 0.001, 1.8 },
		}),
		CAP,
		{ flat = true, name = "cap" }
	)
	-- The motor's air vents: a slot on each side of the lid.
	local ventGeos = {}
	for i = 0, M.VACUUM_DRUM.sides - 1 do
		local azimuth = ((i + 0.5) / M.VACUUM_DRUM.sides) * TURN
		local s = M.vacuumLidSurface(G, azimuth, 0.5, 0.004)
		local across = Vector3.new(math.cos(azimuth), 0, -math.sin(azimuth))
		local normal = vec(s.normal)
		table.insert(ventGeos, applyCFrame(G.box(0.13, 0.1, 0.02), CFrame.fromMatrix(vec(s.at), across, normal:Cross(across), normal)))
	end
	local vents = G.part(G.merge(table.unpack(ventGeos)), VENT, { name = "vents" })
	torso:add(lid, cap, vents)

	-- A plate riveted over a hole in his left side, crooked.
	local plate = G.group("plate")
	local PLATE_AT = -1.57
	plate.position:copy(M.vacuumDrumSurface(G, PLATE_AT, 0.9, 0.012))
	plate.quaternion = CFrame.fromEulerAnglesYXZ(0, PLATE_AT, 0.2) -- rotation.set(0, PLATE_AT, 0.2, 'YXZ')
	plate:add(G.part(G.box(0.34, 0.28, 0.035), PLATE, { flat = true }))
	local rivets = {}
	for _, xy in { { -0.13, 0.1 }, { 0.13, 0.1 }, { -0.13, -0.1 }, { 0.13, -0.1 } } do
		table.insert(rivets, G.cylinder(0.03, 0.03, 0.03, 6):rotateX(math.pi / 2):translate(xy[1], xy[2], 0.025))
	end
	plate:add(G.part(G.merge(table.unpack(rivets)), BOLT))
	torso:add(plate)

	-- Headlights for eyes: a huge one and a small one, each in its housing.
	local eyes = {}
	for _, def in {
		{ "eye-left", -0.42, 0.92, 0.2 },
		{ "eye-right", 0.46, 1.0, 0.135 },
	} do
		local name, azimuth, y, size = def[1], def[2], def[3], def[4]
		local group = G.group(name)
		group.position:copy(M.vacuumDrumSurface(G, azimuth, y, -0.02))
		-- Tilted up a little, like a frog's: the camera of the game looks down on him.
		group.quaternion = CFrame.fromEulerAnglesYXZ(-0.28, azimuth, 0) -- rotation.set(-0.28, azimuth, 0, 'YXZ')
		local housing = G.part(G.cylinder(size * 1.22, size * 1.32, 0.16, 10):rotateX(math.pi / 2), HOUSING, { flat = true })
		housing.position.z = 0.07
		local ball = P.eye(size, { iris = EYE, pupilScale = 0.5 })
		ball.position.z = 0.14
		group:add(housing, ball)
		torso:add(group)
		table.insert(eyes, ball)
	end
	-- A bent shade over the small one: a mean little brow.
	local visor = G.part(G.box(0.38, 0.06, 0.24), VISOR, { flat = true, name = "visor" })
	visor.position:set(0, 0.19, 0.14)
	visor.rotation:set(0.2, 0, 0.3)
	eyes[2].parent:add(visor)

	-- Cloth dust bag plugged into the back: stuffed, patched, tied at the end.
	local bagMount = G.group("bag-mount")
	bagMount.position:set(0, 0.9, -0.62)
	torso:add(bagMount)
	local clamp = G.part(G.cylinder(0.3, 0.33, 0.12, 10):rotateX(math.pi / 2), CLAMP, { flat = true })
	clamp.position.z = -0.1
	bagMount:add(clamp)
	local bag = G.group("bag")
	bagMount:add(bag)
	local size = M.VACUUM_BAG.size
	local center = M.VACUUM_BAG.center
	local sack = G.part(G.icosahedron(1):scale(size[1], size[2], size[3]), BAG, { flat = true, name = "sack" })
	sack.position:set(center[1], center[2], center[3])
	bag:add(sack)
	local patches = G.group("bag-patches")
	bag:add(patches)
	for _, def in {
		{ math.pi + 0.5, 0.95, 0.27, 0.23, 0.3, PATCH_A },
		{ math.pi - 0.75, -0.05, 0.24, 0.24, -0.25, PATCH_B },
	} do
		local azimuth, elevation, width, height, twist, color = def[1], def[2], def[3], def[4], def[5], def[6]
		local s = M.vacuumBagSurface(G, azimuth, elevation, 0.005)
		local patch = G.part(G.box(width, height, 0.05), color, { flat = true })
		patch.position:copy(s.at)
		patch:setRotationFromUnitVectors(FRONT, s.normal)
		patch.quaternion = patch.quaternion * CFrame.fromAxisAngle(Vector3.zAxis, twist)
		-- Big clumsy stitches across its edges.
		local stitchGeos = {}
		for _, st in {
			{ -width / 2, 0.05, 0 },
			{ -width / 2, -0.06, 0 },
			{ width / 2, 0.03, 0 },
			{ width / 2, -0.07, 0 },
			{ 0.04, height / 2, math.pi / 2 },
			{ -0.06, height / 2, math.pi / 2 },
			{ 0.02, -height / 2, math.pi / 2 },
		} do
			table.insert(stitchGeos, G.box(0.1, 0.022, 0.02):rotateZ(st[3] + 0.2):translate(st[1], st[2], 0.03))
		end
		local stitches = G.part(G.merge(table.unpack(stitchGeos)), STITCH)
		patch:add(stitches)
		patches:add(patch)
	end
	-- The tied end sticks out up and back, and wags like a tail.
	local TAIL_TILT = -0.6
	local bagTail = G.group("bag-tail")
	bagTail.position:copy(M.vacuumBagSurface(G, math.pi, 0.7, -0.03).at)
	bagTail.rotation.x = TAIL_TILT
	bag:add(bagTail)
	local knot = G.group("bag-knot")
	bagTail:add(knot)
	local twine = G.part(G.torus(0.07, 0.028, 5, 8):rotateX(math.pi / 2), TWINE)
	twine.position.y = 0.06
	-- TS scales the cone geometry by (1.25, 1, 0.8); done on the node so the cylinder pieces scale right.
	local tuft = G.part(G.cone(0.16, 0.26, 6):rotateX(math.pi), KNOT, { flat = true })
	tuft.scale:set(1.25, 1, 0.8)
	tuft.position.y = 0.17
	knot:add(twine, tuft)

	-- The hose: its socket stays on the drum; the hose and the nozzle swing from it.
	local socket = G.part(G.cylinder(0.2, 0.22, 0.16, 8), CUFF, { flat = true, name = "socket" })
	socket.position:copy(SOCKET)
	socket:setRotationFromUnitVectors(UP, HOSE_TANGENT0)
	torso:add(socket)
	local hose = G.group("hose")
	hose.position:copy(SOCKET)
	torso:add(hose)
	local even = {}
	for i = 0, HOSE_SEGMENTS / 2 do
		table.insert(even, i * 2)
	end
	local tube = G.part(hoseShell(even, 0.115), HOSE, { flat = true })
	-- The accordion: a fat rib every other stretch (TS: a ring bulging from 0.112 to 0.166).
	local ribGeos = {}
	for k = 0, HOSE_SEGMENTS / 4 - 1 do
		table.insert(ribGeos, hoseShell({ k * 4 + 1, k * 4 + 3 }, 0.15))
	end
	local ribs = G.part(G.merge(table.unpack(ribGeos)), HOSE_RIB, { flat = true })
	-- Mended with tape where it cracked.
	local tape = G.part(hoseShell({ 24, 25, 26, 27, 28 }, 0.178), TAPE, { flat = true, name = "hose-tape" })
	hose:add(tube, ribs, tape)

	-- The nozzle, his mouth: an elbow joint and a wide flat head that opens, with bristles for teeth.
	local nozzle = G.group("nozzle")
	nozzle.position:copy(HOSE_POINTS[HOSE_SEGMENTS + 1])
	hose:add(nozzle)
	nozzle:add(G.part(G.sphere(0.17), CUFF, { flat = true }))
	local head = G.group("nozzle-head")
	head.position:set(-0.1, -0.02, 0.05)
	head.rotation.x = 0.16
	nozzle:add(head)
	local MOUTH_DEPTH = 0.42
	local MOUTH_WIDTH = 1.1
	local lowerJaw = G.group("jaw-lower")
	head:add(lowerJaw)
	lowerJaw:add(centered(jawGeometry(0.3, MOUTH_WIDTH, MOUTH_DEPTH, 0.1, 0.07, true), NOZZLE, { flat = true }))
	local tongue = G.part(jawGeometry(0.22, MOUTH_WIDTH - 0.08, MOUTH_DEPTH - 0.03, 0.012, 0.012), MOUTH)
	lowerJaw:add(tongue)
	lowerJaw:add(G.part(bristles(7, MOUTH_WIDTH - 0.24, MOUTH_DEPTH - 0.04, false), BRISTLE, { flat = true }))
	local jaw = G.group("jaw")
	head:add(jaw)
	jaw:add(centered(jawGeometry(0.3, MOUTH_WIDTH, MOUTH_DEPTH, 0.14, 0.1), NOZZLE, { flat = true }))
	jaw:add(G.part(jawGeometry(0.22, MOUTH_WIDTH - 0.08, MOUTH_DEPTH - 0.03, 0.012, 0.012, true), MOUTH))
	jaw:add(G.part(bristles(8, MOUTH_WIDTH - 0.12, MOUTH_DEPTH - 0.04, true), BRISTLE, { flat = true }))
	local lip = G.part(G.box(MOUTH_WIDTH + 0.03, 0.06, 0.07), LIP, { flat = true })
	lip.position:set(0, 0.085, MOUTH_DEPTH - 0.03)
	jaw:add(lip)

	-- The turbo's whirlwind (the super): spiral arms of dust on the ground, as wide as it pulls, and
	-- dust balls sucked in along them. Hidden, and shrunk to nothing so that it does not count in the
	-- model's size, until the turbine is on.
	local vortex = G.group("vortex")
	vortex.visible = false
	vortex.scale:setScalar(0.001)
	root:add(vortex)
	local fill = G.part(G.circle(TURBO_RADIUS):rotateX(-math.pi / 2), VORTEX_FILL, { transparency = 1 - 0.16, castShadow = false })
	fill.position.y = 0.06
	local vortexRim = G.part(G.ring(TURBO_RADIUS - 0.13, TURBO_RADIUS, 48):rotateX(-math.pi / 2), VORTEX_RIM, {
		neon = true,
		transparency = 1 - 0.7,
		castShadow = false,
	})
	vortexRim.position.y = 0.08
	local arms = G.part(vortexArms(), VORTEX_ARM, { transparency = 1 - 0.5, castShadow = false })
	arms.position.y = 0.1
	local innerArms = G.part(vortexArms(), VORTEX_ARM, { transparency = 1 - 0.5, castShadow = false })
	innerArms.position.y = 0.11
	innerArms.scale:set(0.55, 1, 0.55)
	vortex:add(fill, vortexRim, arms, innerArms)
	local specks = {}
	for _ = 1, 10 do
		local speck = G.part(G.icosahedron(1), VORTEX_SPECK, { transparency = 1 - 0.8, castShadow = false })
		vortex:add(speck)
		table.insert(specks, speck)
	end

	local function animate(state)
		local time, moving, attackAge, spinning = state.time, state.moving, state.attackAge, state.spinning
		local freq = if moving then 10 else 2.2
		local phase = math.sin(time * freq)
		-- The gulp: the nozzle lunges out and comes back; the bag puffs up at once and sags slowly.
		local gulping = not spinning and attackAge >= 0 and attackAge < 0.3
		local k = if gulping then attackAge / 0.3 else 1
		local lunge = if gulping then math.sin(k * math.pi) else 0
		local puff = if gulping then math.sin(math.sqrt(k) * math.pi) else 0

		-- He rolls: the wheels turn (the bent one wobbles), the caster flutters, the drum rattles and rocks.
		local roll = if spinning then time * 18 elseif moving then time * 9 else 0
		wheels[1].rotation.x = roll
		wheels[2].rotation.x = roll
		caster.rotation.y = if spinning then time * 25 elseif moving then math.sin(time * 23) * 0.6 else 0
		body.position.y = if moving then math.abs(math.sin(time * freq)) * 0.035 else 0
		body.rotation.y = if spinning then time * 14 else 0
		torso.position.x = if moving or spinning then 0 else math.sin(time * 37) * 0.004
		torso.rotation.x = if spinning then 0 else (if moving then 0.045 + phase * 0.04 else 0) + lunge * 0.07
		torso.rotation.z = if spinning then 0.09 elseif moving then math.sin(time * freq * 0.5) * 0.05 else math.sin(time * 1.1) * 0.012

		-- The bag breathes; it shakes when he rolls, and swells while the turbine is on.
		local swell = if spinning
			then 1.3 + math.sin(time * 22) * 0.08
			else 1 + puff * 0.4 + (if moving then 0 else math.sin(time * 2.2) * 0.03)
		local wobble = if moving then math.sin(time * freq * 2) * 0.07 else 0
		bag.scale:set(swell * (1 - wobble * 0.5), swell * (1 + wobble), swell)
		bag.rotation.z = if moving then math.sin(time * freq - 0.9) * 0.16 else 0
		bag.rotation.x = if moving then math.cos(time * freq - 0.9) * 0.09 else 0
		local busy = moving or gulping or spinning
		bagTail.rotation:set(TAIL_TILT, 0, math.sin(time * (if busy then 13 else 5)) * (if busy then 0.5 else 0.3))

		-- The hose swings from its socket and stretches like an accordion; the nozzle sniffs around.
		local open
		if spinning then
			-- It whips around, flung outward, the mouth chomping.
			hose.rotation:set(-0.5 + math.sin(time * 9) * 0.14, math.sin(time * 13) * 0.22, 0)
			hose.scale:set(1, 1, 1.2)
			nozzle.rotation:set(0, math.sin(time * 17) * 0.3, 0)
			open = 0.6 + math.sin(time * 31) * 0.3
		else
			hose.rotation:set(-lunge * 0.1 + (if moving then math.sin(time * freq - 1.2) * 0.04 else math.sin(time * 2.2) * 0.015), 0, 0)
			hose.scale:set(1, 1, 1 + lunge * 0.24)
			nozzle.rotation:set(
				0,
				if gulping then 0 else math.sin(time * (if moving then freq * 0.5 else 1.7)) * (if moving then 0.2 else 0.14),
				0
			)
			open = 0.2 + lunge * 0.75 + (if moving then math.abs(phase) * 0.08 else math.sin(time * 2.2) * 0.03)
		end
		jaw.rotation.x = -open
		lowerJaw.rotation.x = open * 0.25

		-- Eyes pop when he gulps, and squeeze shut with the effort of the turbo.
		local stare = if spinning then 0.55 else 1 + lunge * 0.14
		for _, ball in eyes do
			ball.scale:set(if spinning then 1 else stare, stare, 0.65)
		end
		visor.rotation.z = 0.3 + (if spinning then 0.15 else -lunge * 0.25)

		vortex.visible = spinning
		vortex.scale:setScalar(if spinning then 1 else 0.001)
		if spinning then
			-- The arms turn the way that drags the eye inward.
			arms.rotation.y = time * 4.5
			innerArms.rotation.y = time * 7 + 1
			vortexRim.rotation.y = -time * 0.8
			local pulse = 1 + math.sin(time * 9) * 0.02
			fill.scale:set(pulse, 1, pulse)
			fill:setTransparency(1 - (0.15 + math.sin(time * 9) * 0.04))
			vortexRim:setTransparency(1 - (0.62 + math.sin(time * 9) * 0.12))
			-- Each dust ball spirals in from the edge, rising as it nears the nozzle.
			for idx, speck in specks do
				local i = idx - 1
				local u = (time * 0.8 + i / #specks) % 1
				local angle = i * 2.4 + u * 5.5 + time * 1.5
				local reach = TURBO_RADIUS - 0.15 - u * (TURBO_RADIUS - 1.0)
				local speckSize = 0.07 + math.sin(u * math.pi) * 0.1
				speck.position:set(math.cos(angle) * reach, 0.15 + u * u * 0.8, -math.sin(angle) * reach)
				speck.scale:setScalar(speckSize)
				speck.rotation:set(time * 5 + i, time * 3, 0)
			end
		end
	end
	-- The resting pose is the model as built (hats are placed by its top before any animation).
	animate({
		time = 0,
		moving = false,
		attackAge = math.huge,
		dashing = false,
		spinning = false,
		form = "normal",
		heat = 0,
		dizzy = false,
		cloaked = false,
	})

	return { root = root, animate = animate }
end

return setmetatable(M, {
	__call = function(_, G, P)
		return create(G, P)
	end,
})
