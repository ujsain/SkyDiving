--[[
	TutorialConfig (ReplicatedStorage)

	Declarative definition of every tutorial in the game. Pure DATA, no logic.
	The client TutorialController reads this to drive panels + arrows, and the
	server TutorialService reads it to validate step-completion reports.

	--------------------------------------------------------------------------
	Shape
	--------------------------------------------------------------------------
	TUTORIALS = {
		<tutorialId> = {
			order = <number>,          -- display / evaluation order
			steps = {                   -- ARRAY (order matters)
				{
					id     = <string>,      -- unique within this tutorial

					-- Panel content (all optional; omit to show no panel)
					badge  = <string>,
					icon   = <string>,
					msg    = <string>,
					hint   = <string>,

					-- Optional on-screen world arrow.
					-- target is a key understood by ArrowBehavior.targetResolvers.
					arrow  = { target = "plane" | "teleport" },

					-- When does this step become ACTIVE (shown)?
					-- activeOn = { state = "Idle" }  -> active while PlayerState == "Idle"
					activeOn = { state = <string> },

					-- When is this step COMPLETE (advance + save)?
					--   state     = "X"  -> completes when PlayerState becomes "X"
					--   leftState = "X"  -> completes when PlayerState was "X" and changes away
					--   event     = "Name" -> completes when EventHub bindable/remote fires
					completeOn = { state = <string> } | { leftState = <string> } | { event = <string> },
				},
				...
			},
		},
	}

	Adding a new tutorial later (e.g. Shop, EggHatch) = add a new key here.
	No engine code changes required as long as the step uses an existing
	completeOn kind and (if it draws an arrow) an existing arrow target.
]]--

local TutorialConfig = {}

TutorialConfig.TUTORIALS = {

	Skydive = {
		order = 1,
		steps = {
			{
				id  = "goToPlane",
				msg = "\u{2708}\u{FE0F} Head to the plane and board when ready!",
				arrow = { target = "plane" },
				-- planeAvailable: also require the plane NOT to be airborne. While
				-- another player has taken the plane (its PlaneState == "InAir") the
				-- panel + arrow go quiet, then reappear once it parks again.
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
				-- Mirrors the old LandingArrowHandler: done when LEAVING Landed.
				completeOn = { leftState = "Landed" },
			},
		},
	},

	-- Introduced AFTER Skydive completes (TutorialController runs tutorials
	-- sequentially by `order`). Rings are hidden for the player during the
	-- Skydive tutorial and become visible once it's done — which is exactly
	-- when this tutorial begins.
	Rings = {
		order = 2,
		steps = {
			{
				id  = "passRings",
				-- {progress} renders as "0/2", "1/2", … while counting.
				msg = "Fly through {progress} rings to grab coins!",
				-- Panel spans the whole airborne phase (not just freefall) so it
				-- doesn't linger after landing AND is visible while you can actually
				-- reach rings. Trim this list if rings only exist in one phase.
				activeOn   = { states = { "Skydiving", "Gliding" } },
				completeOn = {
					event           = "ringPassed",
					count           = 2,     -- want just 1? set to 1 or delete this line.
					onlyWhileActive = true,  -- only count rings passed during the window above.
					resetOnExit     = true,  -- all 2 must be passed within a single dive.
				},
			},
			{
				id  = "passWingOver",
				activeOn   = { state = "Gliding" },
				completeOn = { state = "Landed" },
			},
		},
	},

	-- Introduced AFTER Rings completes (order = 3).
	-- Wind is suppressed during tutorials 1 and 2 (gated in WindEffect by
	-- the Tutorial_Rings_Done player attribute). Once this tutorial starts,
	-- wind is already blowing and the player just needs to land once.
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

	-- order 4: arrow-only, point at the glider shop when affordable.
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

	-- order 5: arrow at the Basic Egg; completes on EggHatched bindable.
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

	-- order 6: arrow at the fusion machine; completes on FusionDone bindable.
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

	-- order 7: arrow at the locked Bomber Plane; completes when the player owns
	-- ANY purchased plane (server sets the OwnsAnyPlane attribute).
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

	-- order 8: arrow at the Bus once the player has >= 2 trophies; completes
	-- when they click GO to travel (WorldGuiController fires WorldTravelStarted).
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

--------------------------------------------------------------------------------
-- Helpers (shared by client + server)
--------------------------------------------------------------------------------

--- Return the step array for a tutorial, or nil.
function TutorialConfig.getSteps(tutorialId: string)
	local t = TutorialConfig.TUTORIALS[tutorialId]
	return t and t.steps or nil
end

--- Return true if (tutorialId, stepId) is a real, defined step.
function TutorialConfig.isValidStep(tutorialId: string, stepId: string): boolean
	local steps = TutorialConfig.getSteps(tutorialId)
	if not steps then return false end
	for _, step in ipairs(steps) do
		if step.id == stepId then return true end
	end
	return false
end

--- Return an array of every step id for a tutorial (in order).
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
