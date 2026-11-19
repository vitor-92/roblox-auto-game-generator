-- Tuning for the toy. Change numbers here and replay; nothing else needs editing.

return {
	laneX = { -8, 0, 8 },
	laneChangeTime = 0.12, -- seconds to slide between lanes

	startSpeed = 34, -- studs per second
	maxSpeed = 70,
	speedGainPerSecond = 0.35,
	speedAfterGate = 4, -- extra speed each time a stack is banked

	jumpVelocity = 46,
	gravity = 150,
	slideTime = 0.55,

	rowGap = 26, -- studs between rows of things on the road
	spawnAhead = 260,
	despawnBehind = 40,

	gateEverySeconds = 40,
	gateWarnSeconds = 3,

	piecesPerBonus = 10, -- every 10 pieces on the back...
	bonusPerStep = 0.1, -- ...add 10% to what the stack is worth

	branchKnockShare = 0.3, -- a low branch knocks this share off the top
	zigzagWindow = 0.28, -- two lane changes inside this window count as a zigzag
	zigzagMinStack = 12,
	zigzagDrop = 2,

	maxVisiblePieces = 70,
}
