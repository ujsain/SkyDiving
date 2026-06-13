return {
	-- Per-map bests. Key = map name (e.g. "Map1"), value = { score=number, pos={x,y,z} }.
	BestScores = {},

	-- Perfect landings (score == 100)
	Trophies = 0,

	-- Lifetime stats (leaderboard)
	TotalScore = 0,
	TotalJumps = 0,

	-- Currency
	Coins = 0,

	-- Glider inventory & equipped selection
	OwnedGliders  = { "Umbrella" },
	CurrentGlider = "Umbrella",

	-- Tutorial progress (scalable, per-step).
	-- Key = tutorialId, value = { completed = bool, steps = { [stepId] = true } }.
	-- A new tutorial just adds a new key here at runtime; no fixed schema.
	TutorialProgress = {},

	-- Plane unlocks (keys = "MapName_PlaneName", values = true)
	UnlockedPlanes = {},

	-- World unlocks: array of placeIds the player has purchased with trophies.
	-- Default (isDefault=true) worlds are always accessible and are never stored here.
	UnlockedWorlds = {},

	-- Last place the player was in (placeId). Used to redirect on rejoin.
	LastPlaceId = 0,

	-- Pet system
	Pets          = {},
	EquippedPets  = {},
	PetIdCounter  = 0,
}
