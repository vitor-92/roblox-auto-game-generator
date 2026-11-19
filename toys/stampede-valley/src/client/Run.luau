-- Pure rules of a run: no instances, so it can be reasoned about and tested.
-- The client script owns the parts and the input and calls into this.

local Run = {}
Run.__index = Run

export type Config = {
	startSpeed: number,
	maxSpeed: number,
	speedGainPerSecond: number,
	speedAfterGate: number,
	piecesPerBonus: number,
	bonusPerStep: number,
	branchKnockShare: number,
	zigzagWindow: number,
	zigzagMinStack: number,
	zigzagDrop: number,
}

function Run.new(config: Config)
	local self = setmetatable({}, Run)
	self.config = config
	self.banked = 0 -- points kept across runs in this session
	self.bestStack = 0
	self:reset()
	return self
end

function Run:reset()
	self.stack = 0 -- pieces carried now
	self.speed = self.config.startSpeed
	self.distance = 0
	self.time = 0
	self.runBanked = 0 -- points banked in this run
	self.lastLaneChange = -10
	self.alive = true
end

-- What the carried stack would pay if banked now.
function Run:stackValue(): number
	local steps = math.floor(self.stack / self.config.piecesPerBonus)
	return math.floor(self.stack * (1 + steps * self.config.bonusPerStep) + 0.5)
end

function Run:advance(dt: number)
	if not self.alive then
		return
	end
	self.time += dt
	self.speed = math.min(self.config.maxSpeed, self.speed + self.config.speedGainPerSecond * dt)
	self.distance += self.speed * dt
end

function Run:pickUp(count: number)
	self.stack += count
	if self.stack > self.bestStack then
		self.bestStack = self.stack
	end
end

-- Returns how many pieces fell.
function Run:knockTop(): number
	local lost = math.ceil(self.stack * self.config.branchKnockShare)
	self.stack -= lost
	return lost
end

-- A lane change right after another one makes a tall stack shed pieces.
function Run:laneChanged(): number
	local lost = 0
	if
		self.time - self.lastLaneChange < self.config.zigzagWindow
		and self.stack >= self.config.zigzagMinStack
	then
		lost = math.min(self.config.zigzagDrop, self.stack)
		self.stack -= lost
	end
	self.lastLaneChange = self.time
	return lost
end

-- Returns the points banked.
function Run:bank(): number
	local value = self:stackValue()
	self.banked += value
	self.runBanked += value
	self.stack = 0
	self.speed = math.min(self.config.maxSpeed, self.speed + self.config.speedAfterGate)
	return value
end

-- Returns the pieces lost.
function Run:crash(): number
	local lost = self.stack
	self.stack = 0
	self.alive = false
	return lost
end

return Run
