--!nocheck
-- Port of createTeamRing from packages/client/src/render/scene.ts.
-- Colored ring under a hero showing its team (green for the local player). Returns a Scene3
-- node: add it to the hero's Scene3 group (it follows the group's position and squash).
--
--   group:add(TeamRing.createTeamRing(team, hero.radius, hero.id == playerId))
local G = require(script.Parent.Scene3)
local Util = require(script.Parent.Util)

local TeamRing = {}

-- Ring color under the locally controlled hero (green is reserved for the local player).
TeamRing.LOCAL_PLAYER_COLOR = G.PALETTE.healthGreen

-- Height of the ring (model units): the web version uses 0.02; here it must clear the painted
-- arena floor, which is layered a little above y = 0.
TeamRing.HEIGHT = Util.FLAT_LIFT / Util.SCALE

function TeamRing.createTeamRing(team, radius, localPlayer)
	local color = if localPlayer then TeamRing.LOCAL_PLAYER_COLOR else G.TEAM_COLORS[team]
	local ring = G.part(G.ring(radius * 0.85, radius * 1.05, 32), color, {
		name = "team-ring",
		transparency = 0.1,
		castShadow = false,
	})
	ring.rotation.x = -math.pi / 2
	ring.position.y = TeamRing.HEIGHT
	return ring
end

TeamRing.create = TeamRing.createTeamRing

return TeamRing
