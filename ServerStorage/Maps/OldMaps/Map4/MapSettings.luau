--[[
	MapSettings — Map1 (Tropical Airport)
	Per-map configuration. MapService reads this and sends it to clients.
	Only include overrides — anything missing falls back to MapConfig DEFAULTS.
]]

return {
	-- Boundary rectangle (X/Z)
	Boundary = {
		MIN_X = -315,
		MAX_X = 1000,
		MIN_Z = -1000,
		MAX_Z = 1000,
		PUSHBACK_SPEED = 80,
		HARD_TELEPORT_BUFFER = 150,
	},

	-- Fallback spawn CFrame {x, y, z} if no SpawnLocation found
	FallbackSpawnCFrame = { -351, 13, 149.25 },

	-- Wind tuning
	Wind = {
		MinPushStrength  = 14,
		MaxPushStrength  = 25,
		SlowWindStrength = 2,
		DistanceThreshold = 500,
		FastWindParticles = 750,
		SlowWindParticles = 200,
	},

	-- Altitude tuning
	Altitude = {
		HeightValues  = { 200, 500, 1500, 3000 },
		MinAltitude   = 0,
		StudsPerMeter = 1,
		CameraMassiveShakeHeight = 500,
	},

	-- Landing scoring
	Scoring = {
		Tiers = {
			{ maxDist = 6,  score = 100, label = "Perfect!",   color = { 255, 215, 0 } },
			{ maxDist = 21, score = 70,  label = "Good!",      color = { 80, 255, 80 } },
			{ maxDist = 36, score = 50,  label = "Okay",       color = { 80, 180, 255 } },
		},
		Miss = { score = 0, label = "Try again!", color = { 255, 80, 80 } },
	},
}
