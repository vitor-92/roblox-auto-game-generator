--!strict
-- Segment types and visual themes for Daily Tower. Data only, so the
-- generator, the builder and tests share one source of truth.
-- Difficulty runs from 1 (first five segments) to 5 (last five).

export type SegmentType = {
	id: string,
	minDifficulty: number,
	maxDifficulty: number,
	weight: number,
}

export type Theme = {
	name: string,
	primary: { number }, -- RGB 0-255
	accent: { number },
	hazard: { number },
	material: string, -- Enum.Material name
	sky: string, -- lighting preset name used by the builder
}

local SegmentCatalog = {}

SegmentCatalog.types = {
	{ id = "gaps", minDifficulty = 1, maxDifficulty = 5, weight = 3 },
	{ id = "steps", minDifficulty = 1, maxDifficulty = 3, weight = 2 },
	{ id = "zigzag", minDifficulty = 1, maxDifficulty = 4, weight = 2 },
	{ id = "truss", minDifficulty = 1, maxDifficulty = 3, weight = 1 },
	{ id = "narrow", minDifficulty = 2, maxDifficulty = 5, weight = 2 },
	{ id = "conveyor", minDifficulty = 2, maxDifficulty = 4, weight = 2 },
	{ id = "moving", minDifficulty = 2, maxDifficulty = 5, weight = 3 },
	{ id = "spinner", minDifficulty = 3, maxDifficulty = 5, weight = 2 },
	{ id = "vanishing", minDifficulty = 3, maxDifficulty = 5, weight = 2 },
	{ id = "lasers", minDifficulty = 4, maxDifficulty = 5, weight = 2 },
	{ id = "pillars", minDifficulty = 2, maxDifficulty = 5, weight = 2 },
	{ id = "spiral", minDifficulty = 1, maxDifficulty = 4, weight = 2 },
	{ id = "elevator", minDifficulty = 2, maxDifficulty = 5, weight = 1 },
	{ id = "crumble", minDifficulty = 3, maxDifficulty = 5, weight = 2 },
	{ id = "dropdown", minDifficulty = 1, maxDifficulty = 3, weight = 1 },
	{ id = "islands", minDifficulty = 2, maxDifficulty = 5, weight = 2 },
	{ id = "laserBeam", minDifficulty = 4, maxDifficulty = 5, weight = 1 },
	{ id = "ferry", minDifficulty = 2, maxDifficulty = 5, weight = 2 },
	{ id = "collapse", minDifficulty = 3, maxDifficulty = 5, weight = 2 },
	{ id = "windySteps", minDifficulty = 2, maxDifficulty = 4, weight = 2 },
	{ id = "stones", minDifficulty = 3, maxDifficulty = 5, weight = 2 },
	{ id = "sweepers", minDifficulty = 3, maxDifficulty = 5, weight = 2 },
	{ id = "funnel", minDifficulty = 1, maxDifficulty = 3, weight = 2 },
	{ id = "switchback", minDifficulty = 2, maxDifficulty = 5, weight = 2 },
	{ id = "treadmill", minDifficulty = 2, maxDifficulty = 5, weight = 1 },
	{ id = "wave", minDifficulty = 1, maxDifficulty = 4, weight = 2 },
	{ id = "gauntlet", minDifficulty = 4, maxDifficulty = 5, weight = 1 },
	{ id = "hopscotch", minDifficulty = 2, maxDifficulty = 5, weight = 2 },
	{ id = "relay", minDifficulty = 3, maxDifficulty = 5, weight = 2 },
	{ id = "bigSteps", minDifficulty = 3, maxDifficulty = 5, weight = 1 },
} :: { SegmentType }

SegmentCatalog.themes = {
	{
		name = "Sunrise",
		primary = { 255, 170, 90 },
		accent = { 255, 240, 200 },
		hazard = { 220, 50, 60 },
		material = "SmoothPlastic",
		sky = "dawn",
	},
	{
		name = "Glacier",
		primary = { 140, 200, 255 },
		accent = { 235, 250, 255 },
		hazard = { 255, 80, 120 },
		material = "Ice",
		sky = "day",
	},
	{
		name = "Neon Night",
		primary = { 120, 70, 255 },
		accent = { 0, 255, 220 },
		hazard = { 255, 40, 160 },
		material = "Neon",
		sky = "night",
	},
	{
		name = "Jungle",
		primary = { 70, 170, 90 },
		accent = { 230, 220, 120 },
		hazard = { 230, 90, 40 },
		material = "Grass",
		sky = "day",
	},
	{
		name = "Lava Works",
		primary = { 90, 80, 85 },
		accent = { 255, 140, 40 },
		hazard = { 255, 60, 20 },
		material = "Slate",
		sky = "dusk",
	},
	{
		name = "Candy",
		primary = { 255, 150, 200 },
		accent = { 255, 255, 255 },
		hazard = { 120, 60, 200 },
		material = "SmoothPlastic",
		sky = "day",
	},
} :: { Theme }

return SegmentCatalog
