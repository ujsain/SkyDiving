local TutorialConfig = {}

TutorialConfig.TUTORIALS = {

	Skydive = {
		order = 1,
		steps = {
			{
				id  = "goToPlane",
				msg = "\u{2708}\u{FE0F} Head to the plane and board when ready!",
				arrow = { target = "plane" },
				activeOn   = { state = "Idle", planeAvailable = true },
				completeOn = { state = "Boarding" },
			},
			{
				id  = "board",
				msg = "\u{1FA82} Hold on \u{2014} you're about to jump!",
				activeOn   = { state = "Boarding" },
				completeOn = { state = "Cutscene" },
			},
			{
				id  = "cutscene",
				msg = "\u{1FA82} Hold on \u{2014} get ready to jump!",
				activeOn   = { state = "Cutscene" },
				completeOn = { state = "Skydiving" },
			},
			{
				id  = "skydiving",
				msg = "You're skydiving! Steer toward the target.",
				activeOn   = { state = "Skydiving" },
				completeOn = { state = "Gliding" },
			},
			{
				id  = "gliding",
				msg = "\u{1F32C}\u{FE0F} Glider deployed! Aim for the landing zone.",
				activeOn   = { state = "Gliding" },
				completeOn = { state = "Landed" },
			},
			{
				id     = "land",
				msg    = "\u{1F3AF} Great landing! Follow the beam to teleport.",
				msgBad = "\u{1F605} Bad landing! No worries, you can try again \u{2014} follow the beam to teleport.",
				arrow = { target = "teleport" },
				activeOn   = { state = "Landed" },
				completeOn = { leftState = "Landed" },
			},
		},
	},

	Rings = {
		order = 2,
		steps = {
			{
				id  = "passRings",
				msg = "Fly through {progress} rings to grab coins!",
				activeOn   = { states = { "Skydiving", "Gliding" } },
				completeOn = {
					event           = "ringPassed",
					count           = 2,
					onlyWhileActive = true,
					resetOnExit     = true,
				},
			},
			{
				id  = "passWingOver",
				activeOn   = { state = "Gliding" },
				completeOn = { state = "Landed" },
			},
		},
	},

	Wind = {
		order = 3,
		steps = {
			{
				id  = "handleWind",
				msg = "\u{1F4A8} Wind is pushing your glider! Steer against it to reach the center.",
				activeOn   = { state = "Gliding" },
				completeOn = { state = "Landed" },
			},
		},
	},

	Shop = {
		order = 4,
		steps = {
			{
				id    = "goToShop",
				arrow = { target = "shop" },
				activeOn   = { state = "Idle", minCoins = 50 },
				completeOn = { minGliders = 2 },
			},
		},
	},

	EggHatch = {
		order = 5,
		steps = {
			{
				id    = "hatchBasicEgg",
				arrow = { target = "basicEgg" },
				activeOn   = { state = "Idle", minCoins = 10 },
				completeOn = { event = "EggHatched" },
			},
		},
	},

	PetFusion = {
		order = 6,
		steps = {
			{
				id    = "goToFusion",
				arrow = { target = "fusion" },
				activeOn   = { state = "Idle", minPets = 4 },
				completeOn = { event = "FusionDone" },
			},
		},
	},

	PlaneUnlock = {
		order = 7,
		steps = {
			{
				id    = "unlockPlane",
				arrow = { target = "bomberPlane" },
				activeOn   = { state = "Idle" },
				completeOn = { event = "OwnsAnyPlane" },
			},
		},
	},

	MapVisit = {
		order = 8,
		steps = {
			{
				id    = "visitMap",
				arrow = { target = "bus" },
				activeOn   = { state = "Idle", minTrophies = 2 },
				completeOn = { event = "WorldTravelStarted" },
			},
		},
	},

}

function TutorialConfig.getSteps(tutorialId: string)
	local t = TutorialConfig.TUTORIALS[tutorialId]
	return t and t.steps or nil
end

function TutorialConfig.isValidStep(tutorialId: string, stepId: string): boolean
	local steps = TutorialConfig.getSteps(tutorialId)
	if not steps then return false end
	for _, step in ipairs(steps) do
		if step.id == stepId then return true end
	end
	return false
end

function TutorialConfig.stepIds(tutorialId: string): { string }
	local ids = {}
	local steps = TutorialConfig.getSteps(tutorialId)
	if steps then
		for _, step in ipairs(steps) do
			table.insert(ids, step.id)
		end
	end
	return ids
end

return TutorialConfig
