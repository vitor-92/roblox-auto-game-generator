--!nocheck
-- Scene3: a tiny Three.js-like scene graph over Roblox Parts, so the character
-- models of the web version (packages/client/src/models) port almost line by line.
--
--   local G = require(Render.Scene3)
--   local root = G.group("carrot-sniper")
--   local shin = G.part(G.cylinder(0.05, 0.05, 0.72, 6), 0xd96a0a)
--   shin.position.y = -0.38
--   root:add(shin)
--   ...
--   local view = G.mount(root, workspace)   -- creates the Parts
--   G.render(root, CFrame.new(...))          -- every frame, after animate()
--
-- Coordinates match Three.js: right-handed, +Y up, model front faces +Z.
-- Node transform = translate(position) * rotate(Euler XYZ, like Three's default) * scale.
-- Non-uniform scale is carried down the tree per axis (no shear), which is enough for
-- squash-and-stretch.

local G = {}

----------------------------------------------------------------------------
-- Mutable vectors (Three's Vector3 / Euler API subset)
----------------------------------------------------------------------------
local Vec = {}
Vec.__index = Vec

function G.v3(x, y, z)
	return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, Vec)
end

function Vec:set(x, y, z)
	self.x, self.y, self.z = x, y, z
	return self
end
function Vec:setScalar(s)
	self.x, self.y, self.z = s, s, s
	return self
end
function Vec:copy(v)
	self.x, self.y, self.z = v.x, v.y, v.z
	return self
end
function Vec:clone()
	return G.v3(self.x, self.y, self.z)
end
function Vec:add(v)
	self.x += v.x
	self.y += v.y
	self.z += v.z
	return self
end
function Vec:sub(v)
	self.x -= v.x
	self.y -= v.y
	self.z -= v.z
	return self
end
function Vec:subVectors(a, b)
	self.x, self.y, self.z = a.x - b.x, a.y - b.y, a.z - b.z
	return self
end
function Vec:addScaledVector(v, k)
	self.x += v.x * k
	self.y += v.y * k
	self.z += v.z * k
	return self
end
function Vec:multiplyScalar(k)
	self.x *= k
	self.y *= k
	self.z *= k
	return self
end
function Vec:length()
	return math.sqrt(self.x * self.x + self.y * self.y + self.z * self.z)
end
function Vec:normalize()
	local l = self:length()
	if l > 0 then
		self:multiplyScalar(1 / l)
	end
	return self
end
function Vec:lerp(v, t)
	self.x += (v.x - self.x) * t
	self.y += (v.y - self.y) * t
	self.z += (v.z - self.z) * t
	return self
end
function Vec:toVector3()
	return Vector3.new(self.x, self.y, self.z)
end

----------------------------------------------------------------------------
-- Colors
----------------------------------------------------------------------------
local colorCache = {}
function G.color(hex)
	local c = colorCache[hex]
	if not c then
		c = Color3.fromRGB(bit32.band(bit32.rshift(hex, 16), 255), bit32.band(bit32.rshift(hex, 8), 255), bit32.band(hex, 255))
		colorCache[hex] = c
	end
	return c
end

-- Same tokens as packages/client/src/render/materials.ts
G.PALETTE = {
	soil900 = 0x1d2b1a,
	leaf500 = 0x4caf50,
	carrot500 = 0xff8a1f,
	tomato500 = 0xff4d4d,
	teamBlue = 0x3d8bff,
	alienMint = 0x7cfccf,
	superGold = 0xffb300,
	healthGreen = 0x6ee26e,
	robotSteel = 0xb0bec5,
	outline = 0x1a1a1a,
	cream = 0xfff3d6,
	-- Function colors of the farm-machine robots (design/README.md).
	tractorRed = 0xb8432f,
	harvestYellow = 0xf2c12e,
	hay = 0xe8c35a,
	water500 = 0x2ec4d6,
	wood500 = 0x9c6b43,
}
G.TEAM_COLORS = { blue = G.PALETTE.teamBlue, red = G.PALETTE.tomato500 }

----------------------------------------------------------------------------
-- Geometries: each is a list of pieces { shape, size (Vector3), cf (CFrame) }
-- in the geometry's own space. Roblox has no cone/frustum/torus, so those are
-- approximated with stacks and rings of cylinders.
----------------------------------------------------------------------------
local Geo = {}
Geo.__index = Geo

local function geometry(pieces)
	return setmetatable({ pieces = pieces }, Geo)
end

-- Like BufferGeometry.translate: moves every piece.
function Geo:translate(x, y, z)
	local off = CFrame.new(x, y, z)
	for _, p in self.pieces do
		p.cf = off * p.cf
	end
	return self
end

-- Like BufferGeometry.rotateX/Y/Z.
function Geo:rotateX(a)
	local r = CFrame.Angles(a, 0, 0)
	for _, p in self.pieces do
		p.cf = r * p.cf
	end
	return self
end
function Geo:rotateY(a)
	local r = CFrame.Angles(0, a, 0)
	for _, p in self.pieces do
		p.cf = r * p.cf
	end
	return self
end
function Geo:rotateZ(a)
	local r = CFrame.Angles(0, 0, a)
	for _, p in self.pieces do
		p.cf = r * p.cf
	end
	return self
end
function Geo:scale(x, y, z)
	for _, p in self.pieces do
		local pos = p.cf.Position
		local rot = p.cf.Rotation
		p.cf = CFrame.new(pos.X * x, pos.Y * y, pos.Z * z) * rot
		-- Each piece axis stretches by the scale seen along it (no shear).
		local function along(v)
			return math.sqrt((v.X * x) ^ 2 + (v.Y * y) ^ 2 + (v.Z * z) ^ 2)
		end
		p.size = Vector3.new(p.size.X * along(rot.RightVector), p.size.Y * along(rot.UpVector), p.size.Z * along(rot.LookVector))
	end
	return self
end

-- Roblox cylinders run along X; Three's run along Y.
local CYL_UP = CFrame.Angles(0, 0, math.pi / 2)
local MIN = 0.02

local function cylPiece(r, h, cf)
	r = math.max(r, MIN / 2)
	return { shape = "Cylinder", size = Vector3.new(math.max(h, MIN), r * 2, r * 2), cf = cf * CYL_UP }
end

function G.box(w, h, d)
	return geometry({ { shape = "Block", size = Vector3.new(math.max(w, MIN), math.max(h, MIN), math.max(d, MIN)), cf = CFrame.new() } })
end

function G.sphere(r)
	r = math.max(r, MIN / 2)
	return geometry({ { shape = "Sphere", size = Vector3.new(r * 2, r * 2, r * 2), cf = CFrame.new() } })
end

-- Polyhedra are drawn as spheres; octahedra as diamonds (rotated cubes) so stars read as stars.
G.icosahedron = G.sphere
G.dodecahedron = G.sphere
G.tetrahedron = G.sphere
function G.octahedron(r)
	local s = r * 1.15
	return geometry({ { shape = "Block", size = Vector3.new(s, s, s), cf = CFrame.Angles(math.pi / 4, 0, math.pi / 4) } })
end

-- CylinderGeometry(radiusTop, radiusBottom, height): centered, along Y.
-- Tapered cylinders become a short stack of straight ones.
function G.cylinder(rt, rb, h, _segments)
	rb = rb or rt
	h = h or 1
	if math.abs(rt - rb) <= 0.12 * math.max(rt, rb) then
		return geometry({ cylPiece((rt + rb) / 2, h, CFrame.new()) })
	end
	local n = if math.max(rt, rb) > 0.4 then 3 else 2
	local pieces = {}
	for i = 0, n - 1 do
		local t0, t1 = i / n, (i + 1) / n
		local tm = (t0 + t1) / 2
		local r = rb + (rt - rb) * tm
		local y = -h / 2 + h * tm
		table.insert(pieces, cylPiece(r, h / n * 1.02, CFrame.new(0, y, 0)))
	end
	return geometry(pieces)
end

-- ConeGeometry(radius, height): tip at +Y.
function G.cone(r, h, segments)
	return G.cylinder(0, r, h, segments)
end

-- CapsuleGeometry(radius, length): cylinder of `length` plus two caps, along Y.
function G.capsule(r, len)
	return geometry({
		cylPiece(r, len, CFrame.new()),
		{ shape = "Sphere", size = Vector3.new(r * 2, r * 2, r * 2), cf = CFrame.new(0, len / 2, 0) },
		{ shape = "Sphere", size = Vector3.new(r * 2, r * 2, r * 2), cf = CFrame.new(0, -len / 2, 0) },
	})
end

-- TorusGeometry(radius, tube): ring in the XY plane around the Z axis.
function G.torus(R, tube, _radial, tubular, arc)
	arc = arc or math.pi * 2
	local n = math.clamp(math.floor((tubular or 12) * 0.6 * arc / (math.pi * 2) + 0.5), 4, 9)
	local pieces = {}
	local segLen = arc * R / n * 1.12
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * arc
		-- The cylinder's X axis follows the tangent (perpendicular to the radius).
		local cf = CFrame.new(R * math.cos(a), R * math.sin(a), 0) * CFrame.Angles(0, 0, a + math.pi / 2)
		table.insert(pieces, { shape = "Cylinder", size = Vector3.new(math.max(segLen, MIN), tube * 2, tube * 2), cf = cf })
	end
	return geometry(pieces)
end

-- RingGeometry(inner, outer): flat ring in the XY plane.
function G.ring(inner, outer, segments)
	local R = (inner + outer) / 2
	local w = outer - inner
	local n = math.clamp(math.floor((segments or 16) * 0.75), 8, 12)
	local pieces = {}
	local segLen = 2 * math.pi * R / n * 1.1
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * math.pi * 2
		table.insert(pieces, {
			shape = "Block",
			size = Vector3.new(math.max(segLen, MIN), math.max(w, MIN), MIN),
			cf = CFrame.new(R * math.cos(a), R * math.sin(a), 0) * CFrame.Angles(0, 0, a + math.pi / 2),
		})
	end
	return geometry(pieces)
end

-- CircleGeometry(radius): flat disc in the XY plane facing +Z.
function G.circle(r)
	return geometry({ { shape = "Cylinder", size = Vector3.new(MIN, r * 2, r * 2), cf = CFrame.Angles(0, math.pi / 2, 0) } })
end

-- PlaneGeometry(w, h): flat in the XY plane.
function G.plane(w, h)
	return geometry({ { shape = "Block", size = Vector3.new(w, h, MIN), cf = CFrame.new() } })
end

-- A straight cylinder from point a to point b (stands in for TubeGeometry / limbs).
function G.segment(a, b, r)
	local d = Vector3.new(b.x - a.x, b.y - a.y, b.z - a.z)
	local len = d.Magnitude
	local mid = Vector3.new((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2)
	local cf = if len > 1e-6 then CFrame.lookAt(mid, mid + d) * CFrame.Angles(0, math.pi / 2, 0) else CFrame.new(mid)
	return geometry({ { shape = "Cylinder", size = Vector3.new(math.max(len, MIN), r * 2, r * 2), cf = cf } })
end

-- TubeGeometry along a list of points: one cylinder per step.
function G.tube(points, r)
	local pieces = {}
	for i = 1, #points - 1 do
		for _, p in G.segment(points[i], points[i + 1], r).pieces do
			table.insert(pieces, p)
		end
	end
	return geometry(pieces)
end

-- Joins several geometries (each may have been translated) into one.
function G.merge(...)
	local pieces = {}
	for _, g in { ... } do
		for _, p in g.pieces do
			table.insert(pieces, { shape = p.shape, size = p.size, cf = p.cf })
		end
	end
	return geometry(pieces)
end

----------------------------------------------------------------------------
-- Nodes
----------------------------------------------------------------------------
local Node = {}
Node.__index = Node

local function newNode(name)
	return setmetatable({
		name = name or "",
		position = G.v3(),
		rotation = G.v3(), -- Euler XYZ radians
		scale = G.v3(1, 1, 1),
		quaternion = nil, -- optional CFrame rotation overriding `rotation`
		visible = true,
		children = {},
		parent = nil,
		userData = {},
	}, Node)
end

function G.group(name)
	return newNode(name)
end

-- part(geometry, colorHex, options) — the building block of every model.
-- options: { neon = bool, glass = bool, transparency = 0..1, material = Enum.Material, flat = ignored, outline = ignored }
function G.part(geo, color, options)
	options = options or {}
	local n = newNode(options.name)
	n.geometry = geo
	n.color = color
	n.options = options
	n.transparency = options.transparency or (if options.glass then 0.45 else 0)
	return n
end
G.mesh = G.part

function Node:add(...)
	for _, child in { ... } do
		if child.parent then
			child.parent:remove(child)
		end
		child.parent = self
		table.insert(self.children, child)
	end
	return self
end

function Node:remove(child)
	local i = table.find(self.children, child)
	if i then
		table.remove(self.children, i)
		child.parent = nil
	end
	return self
end

function Node:traverse(fn)
	fn(self)
	for _, c in self.children do
		c:traverse(fn)
	end
end

function Node:getObjectByName(name)
	if self.name == name then
		return self
	end
	for _, c in self.children do
		local found = c:getObjectByName(name)
		if found then
			return found
		end
	end
	return nil
end

-- Like Object3D.quaternion.setFromUnitVectors(from, to): stores the rotation as a CFrame.
function Node:setRotationFromUnitVectors(from, to)
	local f = Vector3.new(from.x, from.y, from.z).Unit
	local t = Vector3.new(to.x, to.y, to.z).Unit
	local axis = f:Cross(t)
	local dot = math.clamp(f:Dot(t), -1, 1)
	if axis.Magnitude < 1e-6 then
		if dot > 0 then
			self.quaternion = CFrame.new()
		else
			local ortho = if math.abs(f.X) < 0.9 then Vector3.xAxis else Vector3.yAxis
			self.quaternion = CFrame.fromAxisAngle(f:Cross(ortho).Unit, math.pi)
		end
	else
		self.quaternion = CFrame.fromAxisAngle(axis.Unit, math.acos(dot))
	end
	return self
end

-- Repaints a part now (models that animate color, like the corn heating up).
function Node:setColor(hex)
	self.color = hex
	if self._parts then
		local c = G.color(hex)
		for _, p in self._parts do
			p.Color = c
		end
	end
end

function Node:setTransparency(t)
	self.transparency = t
	self._dirtyVis = true
end

-- Fades a whole subtree (cloak): multiplies every part's own transparency.
function Node:setOpacity(alpha)
	self.opacity = alpha
end

----------------------------------------------------------------------------
-- Mounting and rendering
----------------------------------------------------------------------------
local FAR = CFrame.new(0, -10000, 0)

local function makePart(piece, node, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	-- No shadows (GlobalShadows is off too): moving shadow casters cost a lot of frame time.
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local opts = node.options
	p.Material = opts.material or (if opts.neon then Enum.Material.Neon elseif opts.glass then Enum.Material.Glass else Enum.Material.SmoothPlastic)
	p.Color = G.color(node.color or 0xffffff)
	p.Size = piece.size
	if piece.shape == "Sphere" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	elseif piece.shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Name = if node.name ~= "" then node.name else "p"
	p.CFrame = FAR
	p.Parent = parent
	return p
end

-- Creates the Parts for every mesh node under `root`, inside a new Model parented to `parent`.
function G.mount(root, parent, name)
	local model = Instance.new("Model")
	model.Name = name or (if root.name ~= "" then root.name else "Scene3")
	local list = {}
	root:traverse(function(n)
		if n.geometry and not n._parts then
			n._parts = {}
			n._sizes = {}
			n._cfs = {}
			n._parked = false
			for i, piece in n.geometry.pieces do
				n._parts[i] = makePart(piece, n, model)
				n._sizes[i] = piece.size
				n._cfs[i] = FAR
			end
		end
	end)
	model.Parent = parent
	root._model = model
	root._partList = list
	return model
end

-- Adds Parts for mesh nodes created after mount (skins add extras before mount, but be safe).
function G.remount(root)
	local model = root._model
	root:traverse(function(n)
		if n.geometry and not n._parts then
			n._parts = {}
			n._sizes = {}
			n._cfs = {}
			n._parked = false
			for i, piece in n.geometry.pieces do
				n._parts[i] = makePart(piece, n, model)
				n._sizes[i] = piece.size
				n._cfs[i] = FAR
			end
		end
	end)
end

local partsBuf, cfBuf = {}, {}

local function scaledSize(size, rot, sx, sy, sz)
	-- Scale each piece axis by the world scale seen along that axis (no shear).
	local r = rot.RightVector
	local u = rot.UpVector
	local b = -rot.LookVector
	local fx = math.sqrt((r.X * sx) ^ 2 + (r.Y * sy) ^ 2 + (r.Z * sz) ^ 2)
	local fy = math.sqrt((u.X * sx) ^ 2 + (u.Y * sy) ^ 2 + (u.Z * sz) ^ 2)
	local fz = math.sqrt((b.X * sx) ^ 2 + (b.Y * sy) ^ 2 + (b.Z * sz) ^ 2)
	return Vector3.new(math.max(size.X * fx, 0.01), math.max(size.Y * fy, 0.01), math.max(size.Z * fz, 0.01))
end

-- Moves a hidden subtree's Parts out of sight once; later frames skip it entirely.
local function park(n, count)
	if n._parts and not n._parked then
		n._parked = true
		for i, p in n._parts do
			if p.Transparency ~= 1 then
				p.Transparency = 1
			end
			count += 1
			partsBuf[count] = p
			cfBuf[count] = FAR
			n._cfs[i] = FAR
		end
	end
	for _, c in n.children do
		count = park(c, count)
	end
	return count
end

local function walk(n, parentCF, psx, psy, psz, opacity, count)
	if not n.visible then
		return park(n, count)
	end
	if n.opacity then
		opacity *= n.opacity
	end
	local pos = n.position
	local rot = n.quaternion or CFrame.fromEulerAnglesXYZ(n.rotation.x, n.rotation.y, n.rotation.z)
	local cf = parentCF * CFrame.new(pos.x * psx, pos.y * psy, pos.z * psz) * rot
	local s = n.scale
	local sx, sy, sz = psx * s.x, psy * s.y, psz * s.z
	local parts = n._parts
	if parts then
		local transparency = 1 - (1 - n.transparency) * opacity
		if transparency >= 0.99 then
			if not n._parked then
				n._parked = true
				for i, p in parts do
					if p.Transparency ~= 1 then
						p.Transparency = 1
					end
					count += 1
					partsBuf[count] = p
					cfBuf[count] = FAR
					n._cfs[i] = FAR
				end
			end
		else
			n._parked = false
			local pieces = n.geometry.pieces
			local unit = sx == 1 and sy == 1 and sz == 1
			for i, p in parts do
				if p.Transparency ~= transparency then
					p.Transparency = transparency
				end
				local pc = pieces[i].cf
				local ppos = pc.Position
				local worldCF = cf * CFrame.new(ppos.X * sx, ppos.Y * sy, ppos.Z * sz) * pc.Rotation
				local size = if unit then pieces[i].size else scaledSize(pieces[i].size, pc.Rotation, sx, sy, sz)
				local last = n._sizes[i]
				if last ~= size and (math.abs(last.X - size.X) + math.abs(last.Y - size.Y) + math.abs(last.Z - size.Z)) > 0.002 then
					p.Size = size
					n._sizes[i] = size
				end
				if n._cfs[i] ~= worldCF then
					n._cfs[i] = worldCF
					count += 1
					partsBuf[count] = p
					cfBuf[count] = worldCF
				end
			end
		end
	end
	for _, c in n.children do
		count = walk(c, cf, sx, sy, sz, opacity, count)
	end
	return count
end

-- Places every Part of the tree. `rootCF` is where the model's origin goes in the world;
-- `worldScale` scales the whole model (number).
-- Parts outside workspace (a ViewportFrame preview) are placed one by one: pass direct = true.
function G.render(root, rootCF, worldScale, direct)
	worldScale = worldScale or 1
	local count = walk(root, rootCF, worldScale, worldScale, worldScale, 1, 0)
	-- Trim the shared buffers to this call's length, then hand them over as they are.
	for i = count + 1, #partsBuf do
		partsBuf[i] = nil
		cfBuf[i] = nil
	end
	if count > 0 then
		if direct or not (root._model and root._model:IsDescendantOf(workspace)) then
			for i = 1, count do
				partsBuf[i].CFrame = cfBuf[i]
			end
		else
			workspace:BulkMoveTo(partsBuf, cfBuf, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

function G.destroy(root)
	if root._model then
		root._model:Destroy()
		root._model = nil
	end
	root:traverse(function(n)
		n._parts = nil
	end)
end

-- Repaints every mesh whose color is a key of `map` (skins).
function G.recolor(root, map)
	root:traverse(function(n)
		if n.geometry and n.color and map[n.color] then
			n.color = map[n.color]
			if n._parts then
				n:setColor(n.color)
			end
		end
	end)
end

return G
