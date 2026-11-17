-- Builds every character, unit and skin model with the real code: `lune run tests/client/models`.
-- Fails if any falls back to the placeholder or warns.
local process = require("@lune/process")
local H = require("./harness")
local S = H.S
local CFrame = H.roblox.CFrame

local Client = H.node(H.ROOT .. "/src/client")
local Models = H.req(Client.Models)
local G = H.req(Client.Render.Scene3)

local failures = 0
local realWarn = warn
local warned = nil
warn = function(...)
	warned = table.concat({ ... }, " ")
	realWarn(...)
end
local function build(label, kind, skin)
	warned = nil
	local ok, model = pcall(Models.create, kind, "blue", skin)
	local parts = 0
	if ok and model then
		local okMount, mountErr = pcall(function()
			G.mount(model.root, H.workspace)
			G.render(model.root, CFrame.new(), 3)
			if model.animate then
				model.animate({ time = 1, moving = true, attackAge = 0.1, dashing = false, spinning = false, dizzy = false, cloaked = false })
			end
			model.root:traverse(function(n)
				if n._parts then
					parts += #n._parts
				end
			end)
			G.destroy(model.root)
		end)
		ok = okMount
		if not okMount then
			model = mountErr
		end
	end
	local fine = ok and not warned and (not Models.hasRealModel or Models.hasRealModel(kind))
	if not fine then
		failures += 1
	end
	print(string.format("%s %-34s %4d parts %s", if fine then "ok  " else "FAIL", label, parts, if warned then warned else (if ok then "" else tostring(model))))
end
for _, id in S.CHARACTER_IDS do
	build(id, id)
	for _, skin in S.SKIN_IDS do
		if S.SKINS and S.SKINS[skin] and S.SKINS[skin].character == id then
			build("  " .. skin, id, skin)
		end
	end
end
for _, id in S.UNIT_IDS do
	build(id, id)
end
print(`failures: {failures}`)
process.exit(if failures > 0 then 1 else 0)
