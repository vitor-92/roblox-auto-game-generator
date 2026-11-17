# Port rules: TypeScript (web) → Luau (Roblox)

Source repo (read-only): `C:\Users\vitor\projects\mobish\repositories\mobishgames`.
Target repo: `C:\Users\vitor\projects\roblox\repositories\hortigang`.

## Sim (`packages/sim/src/*.ts` → `src/shared/Sim/<name>.luau`)

The Sim is pure Luau: **no Roblox APIs** (no `Vector3`, `CFrame`, `game`, `task`, `os.clock`), so it runs in Lune tests.

### Module shape

Every module is a function that fills the shared namespace `S`:

```lua
--!nocheck
-- Port of packages/sim/src/combat.ts
return function(S)
	S.SOME_CONSTANT = 3

	function S.dealDamage(world, target, amount, source) ... end

	local function helper(...) ... end   -- non-exported TS functions stay local
end
```

- File names: the TS name in camelCase (`match-stats.ts` → `matchStats.luau`). Load order is in `src/shared/Sim/order.luau`.
- Exports keep **the same names** as in TS (`S.createWorld`, `S.KITS`, `S.CHARACTERS`, `S.MODES`...). Never `require` another Sim module; always call through `S.` (resolved at call time, so circular TS imports are fine).
- Code that runs at **load time** (data tables built from other modules' data) may use only modules earlier in `order.luau`. If a table needs something later, build it lazily in a function.
- `core.luau` already has: `S.TICK_RATE`, `S.DT`, constants.ts values, `S.vec2`, `S.length`, `S.clampLength`, `S.clamp`, `S.hypot`, `S.round` (JS Math.round), `S.trunc`, `S.jsmod` (JS `%`), `S.sign`, `S.imul`, `S.nextRandom(state) -> {value, state}`, `S.find/findIndex/filter/map/some/every/includes/sum/retain/copy/deepCopy/stableSort/keys`, `S.INF`.

### Translation rules (follow exactly)

| TypeScript | Luau |
|---|---|
| `null` / `undefined` | `nil` (a field that is `null` is simply absent). `x === null` → `x == nil` |
| `a?.b` | `a and a.b` (careful when `a.b` can be `false`) |
| `a ?? b` | `if a ~= nil then a else b` (do **not** use `a or b` when `a` can be `false` or `0`... `0` is truthy in Luau, so `or` is only wrong for `false`) |
| `cond ? a : b` | `if cond then a else b` |
| `arr.length` | `#arr` |
| `arr.push(x)` | `table.insert(arr, x)` |
| `arr[i]` with a 0-based index loop | iterate `for i = 1, #arr` / `for _, v in arr`; arrays are **1-based** |
| `arr.filter/map/find/some/every` | `S.filter/S.map/S.find/S.some/S.every` or plain loops |
| `world.heroes = world.heroes.filter(...)` | `S.retain(world.heroes, pred)` or reassign `S.filter` |
| `arr.splice(i, 1)` | `table.remove(arr, i + 1)` (mind the base) |
| `arr.sort((a,b) => a.x - b.x)` | `S.stableSort(arr, function(a, b) return a.x < b.x end)` (JS sort is stable) |
| `Math.round` | `S.round` (never `math.round`: it rounds halves differently) |
| `Math.floor/ceil/min/max/abs/sqrt/sin/cos/atan2/PI` | `math.*` (`math.atan2(y, x)` exists) |
| `Math.hypot(x, y)` | `S.hypot(x, y)` |
| `Math.trunc(x)`, `x \| 0` | `S.trunc(x)` |
| `a % b` (can be negative) | `S.jsmod(a, b)`; for non-negative operands plain `%` is fine |
| `Infinity` | `math.huge` |
| `{ ...obj, k: v }` | `local t = table.clone(obj); t.k = v` |
| `Record<string, X>` | Luau table keyed by the same string ids (`S.KITS["carrot-sniper"]`) |
| `Object.keys(rec)` / `for (const k in rec)` | ordered key list if order matters (JS keeps insertion order; Luau `pairs` order is random). Keep an explicit `S.CHARACTER_IDS = {...}`-style list in source order wherever TS iterates a record and the order can change results |
| tuple `[a, b]` / `t[0]`, `t[1]` | `{a, b}` / `t[1]`, `t[2]` |
| string literal unions | same strings (`'blue'`, `'carrot-sniper'`, `'sauce'`) |
| discriminated unions (`{ type: 'hit', ... }`) | tables with the same `type` field and field names |
| `===` / `!==` | `==` / `~=` |
| template strings | `` `text {x}` `` or `..` |
| `throw new Error(m)` | `error(m)` |
| bit ops (`>>> 0`, `^`) | `bit32.*` (unsigned 32-bit) |

**Indices that are data** (e.g. `Hero.lane`, `Hero.waypoint`, an index stored in state or compared in tests) keep their **TS values** (0-based, `-1` sentinel). Add `+ 1` only when indexing a Luau array with them. Write a short comment where you do it.

**Numbers must match TS** so the ported tests keep their expected values: same formulas, same order of operations, same rounding, same iteration order (heroes in insertion order, etc.).

**Determinism:** no `math.random`, `os.time`, `os.clock`, `tick()`. Randomness only via `S.nextRandom(world.rngState)`.

### Tests (`*.test.ts` → `tests/sim/<name>.spec.luau`)

Port **every** test. Shape:

```lua
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)   -- port of test-utils.ts: H.run(world, ticks), H.asProjectile(a)...

	describe("tomato kamikaze headbutt (melee)", function()
		it("hits an enemy right in front", function()
			local world = S.createWorld()
			local tom = S.spawnHero(world, "tomato-kamikaze", "blue", { x = 0, y = 0 })
			...
			expect(enemy.hp).toBe(enemy.maxHp - headbutt.damage)
			expect(S.some(events, function(e) return e.type == "melee" end)).toBe(true)
		end)
	end)
end
```

`expect` supports: `toBe, toEqual, toMatchObject, toBeCloseTo(n, digits=2), toBeGreaterThan(OrEqual), toBeLessThan(OrEqual), toBeNull/toBeNil/toBeUndefined, toBeDefined, toBeTruthy, toBeFalsy, toHaveLength, toContain, toThrow`, and `expect(x)["not"].toBe(...)`.
Run: `lune run tests/run` (all) or `lune run tests/run combat` (files whose name contains `combat`).
Do not weaken a test to make it pass: if a ported test fails, the port has a bug (fix the port) unless the test depends on JS-only behaviour (then adapt and leave a comment).

## Client models (`packages/client/src/models/*.ts` → `src/client/Models/<name>.luau`)

Use `src/client/Render/Scene3.luau` (read it first): a Three.js-like scene graph over Parts.

| Three.js | Scene3 |
|---|---|
| `new THREE.Group()` + `.name = 'body'` | `G.group("body")` |
| `part(new THREE.SphereGeometry(r, ...), color, opts)` | `G.part(G.sphere(r), color, opts)` |
| `BoxGeometry(w,h,d)` / `CylinderGeometry(rt,rb,h)` / `ConeGeometry(r,h)` / `TorusGeometry(R,tube,_,seg,arc)` / `CapsuleGeometry(r,len)` / `CircleGeometry(r)` / `RingGeometry(i,o)` / `PlaneGeometry(w,h)` / `Icosahedron/Dodecahedron/OctahedronGeometry(r)` | `G.box / G.cylinder / G.cone / G.torus / G.capsule / G.circle / G.ring / G.plane / G.icosahedron / G.dodecahedron / G.octahedron` |
| `TubeGeometry(curve, ...)` | `G.tube({p1, p2, ...}, r)` with points sampled from the curve (`G.v3`) |
| `LatheGeometry` / `ExtrudeGeometry` | approximate with cylinders / boxes / `G.merge(...)` |
| `geometry.translate(x,y,z)` / `rotateX` | `geo:translate(x,y,z)` / `geo:rotateX(a)` (returns the geometry) |
| `mesh.position.set(x,y,z)`, `.position.y = v`, `.rotation.x = a`, `.scale.set(...)`, `.scale.setScalar(s)` | identical (`node.position:set(x,y,z)`, `node.rotation.x = a`, `node.scale:setScalar(s)`) |
| `parent.add(child)` | `parent:add(child)` |
| `new THREE.Vector3(x,y,z)` | `G.v3(x,y,z)` (supports `subVectors, addScaledVector, normalize, length, clone, copy, lerp`) |
| `mesh.quaternion.setFromUnitVectors(a, b)` | `node:setRotationFromUnitVectors(a, b)` |
| `obj.visible = false` | `node.visible = false` |
| `toon(color)` / `MeshToonMaterial` | the color hex is passed to `G.part` |
| emissive / glowing material | `{ neon = true }` |
| transparent material (`opacity`) | `{ transparency = 1 - opacity }`; glass → `{ glass = true }` |
| animating `material.color.setHex(h)` / lerping colors | `node:setColor(hex)` (compute the lerped hex yourself) |
| `material.opacity = a` at runtime | `node:setTransparency(1 - a)` |
| `PALETTE.x`, `TEAM_COLORS` | `G.PALETTE.x`, `G.TEAM_COLORS` |
| outlines (`withOutline`, `outline: false`) | ignored (drop them) |
| `Math.sin(...)` etc. | `math.sin(...)` |

A model module returns a factory: `return function(G, P) ... return { root = root, animate = function(state) ... end } end`
where `P` is `src/client/Models/parts.luau` (port of `models/parts.ts`). `state` has the same fields as `ModelAnimState` (`time, moving, attackAge, dashing, spinning, form, heat, dizzy, cloaked`; `attackAge` is `math.huge` when never attacked).
Keep node names (`'body'`, `'torso'`, `'weapon'`, `'eye-right'`...) exactly: skins use them.

Skins (`models/skins/<char>.ts` → `src/client/Models/Skins/<char>.luau`): return a table `{ [skinId] = { recolor = { [0xff8a1f] = 0x8e44ad }, hide = {"eye-right"}, extras = function(rig, G, P) ... rig.node("torso"):add(...) end } }`.

Port every part, color and animation faithfully; the geometry approximations are Scene3's job.
Check syntax with `selene src` (or `lune run tests/syntax`) since there is no Studio here.
