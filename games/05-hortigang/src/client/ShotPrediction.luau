--!nocheck
-- Online: draws the player's own basic-attack shots the moment they are fired, before the
-- server confirms them (visual only; the server decides hits). Port of game/shot-prediction.ts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local S = require(ReplicatedStorage.Shared.Sim)

local ShotPrediction = {}
ShotPrediction.__index = ShotPrediction

local ID_BLOCK = 100
local LATE_SERVER_SHOT = 1.0

function ShotPrediction.new()
	local self = setmetatable({}, ShotPrediction)
	self:reset()
	return self
end

function ShotPrediction:reset()
	self.ghosts = {}
	self.nextBlock = 0
	self.unacked = {}
	self.readyAt = 0
	self.known = {}
	self.hidden = {}
	self.finished = {}
	self.accumulator = 0
end

function ShotPrediction:fire(world, hero, input, seq, now)
	if not input.attack or input.super or now < self.readyAt or hero.jamTicks > 0 then
		return
	end
	if hero.ammo - #self.unacked < 1 then
		return
	end
	self.nextBlock -= ID_BLOCK
	local ok, shots = pcall(S.predictShot, world, hero, input, self.nextBlock)
	if not ok or not shots or #shots == 0 then
		return
	end
	self.readyAt = now + (S.KITS[hero.character].fireIntervalSeconds or 0.3)
	table.insert(self.unacked, seq)
	for _, shot in shots do
		table.insert(self.ghosts, { shot = shot, serverId = nil })
	end
end

function ShotPrediction:ack(seq)
	self.unacked = S.filter(self.unacked, function(s)
		return s > seq
	end)
end

function ShotPrediction:update(world, playerId, frameDt, now)
	self.finished = S.filter(self.finished, function(f)
		return f.untilTime > now
	end)
	local present = {}
	for _, p in world.projectiles do
		present[p.id] = true
		if not self.known[p.id] then
			self.known[p.id] = true
			if p.ownerId == playerId then
				local ghost = S.find(self.ghosts, function(g)
					return g.serverId == nil and g.shot.kind == p.kind
				end)
				if ghost then
					ghost.serverId = p.id
					self.hidden[p.id] = true
				else
					local done = S.findIndex(self.finished, function(f)
						return f.kind == p.kind
					end)
					if done then
						table.remove(self.finished, done)
						self.hidden[p.id] = true
					end
				end
			end
		end
	end
	for id in self.known do
		if not present[id] then
			self.known[id] = nil
			self.hidden[id] = nil
		end
	end
	self.ghosts = S.filter(self.ghosts, function(g)
		return g.serverId == nil or present[g.serverId] == true
	end)

	self.accumulator = math.min(self.accumulator + frameDt, 0.25)
	local ticks = math.floor(self.accumulator / S.DT)
	if ticks == 0 then
		return
	end
	self.accumulator -= ticks * S.DT
	local kept = {}
	for _, ghost in self.ghosts do
		local ok, moved = pcall(S.advancePredictedShots, world, { ghost.shot }, ticks)
		local shot = ok and moved and moved[1]
		if shot then
			table.insert(kept, { shot = shot, serverId = ghost.serverId })
		elseif ghost.serverId == nil then
			table.insert(self.finished, { kind = ghost.shot.kind, untilTime = now + LATE_SERVER_SHOT })
		end
	end
	self.ghosts = kept
end

function ShotPrediction:visible(projectiles)
	if #self.ghosts == 0 and next(self.hidden) == nil then
		return projectiles
	end
	local out = {}
	for _, p in projectiles do
		-- A mine that landed is the server's to show: the ghost only stood for the throw.
		if p.parked or not self.hidden[p.id] then
			table.insert(out, p)
		end
	end
	for _, g in self.ghosts do
		table.insert(out, g.shot)
	end
	return out
end

return ShotPrediction
