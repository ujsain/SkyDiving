--[[
	EventHub (ReplicatedStorage)
	Central registry of ALL game events — RemoteEvents, BindableEvents,
	and RemoteFunctions.

	Every event lives as a physical child of this ModuleScript (visible in
	the Explorer). This module exposes them in a table so callers write:
	    local EventHub = require(ReplicatedStorage.EventHub)
	    EventHub.RecordScore:FireServer(score)
	    EventHub.playerLanded.Event:Connect(function() ... end)

	Adding a new event:
	  1. Create the RemoteEvent / BindableEvent as a child of this script
	  2. Add one line below to expose it
]]

local EventHub = {}

local RemoteEvents = script:WaitForChild("RemoteEvents")
local LocalEvents  = script:WaitForChild("LocalEvents")

-- === RemoteEvents (client <-> server) ===

-- Best score: client -> server submission.
EventHub.RecordScore = RemoteEvents:WaitForChild("RecordScore")

-- Coins: single bidirectional remote.
-- Server -> client: (amount, reason, newBalance)         — notification / popup
-- Client -> server: ("spend", amount, itemId)             — spend request
-- Client -> server: ("RingPass", ringName)                — ring pass claim
EventHub.CoinRemote = RemoteEvents:WaitForChild("CoinRemote")

-- Trophies: client -> server when player lands a perfect 100.
EventHub.TrophyRemote = RemoteEvents:WaitForChild("TrophyRemote")

-- Cutscene fade: server -> client.
EventHub.CutsceneFade = RemoteEvents:WaitForChild("CutsceneFade")

-- Plane threw player: server -> client notification.
EventHub.PlaneThrewPlayer = RemoteEvents:WaitForChild("PlaneThrewPlayer")

-- Glider selection: client -> server.
EventHub.SetGliderEvent = RemoteEvents:WaitForChild("SetGliderEvent")

-- Shop buy/equip: client <-> server.
EventHub.ShopRemote = RemoteEvents:WaitForChild("ShopRemote")

-- Map changed: server -> client map swap.
EventHub.MapChanged = RemoteEvents:WaitForChild("MapChanged")

-- Player state sync: client <-> server.
EventHub.PlayerStateChanged = RemoteEvents:WaitForChild("PlayerStateChanged")

-- Tool equip: client -> server.
EventHub.RequestToolEquip = RemoteEvents:WaitForChild("RequestToolEquip")

-- Score broadcast: client -> server -> all clients (3D billboard).
EventHub.BroadcastScore = RemoteEvents:WaitForChild("BroadcastScore")

-- World/Bus: server -> client open world menu.
EventHub.OpenWorldGui = RemoteEvents:WaitForChild("OpenWorldGui")

-- World/Bus: client -> server travel request.
EventHub.TravelRequest = RemoteEvents:WaitForChild("TravelRequest")

-- Plane unlock: client -> server buy request.
EventHub.PlaneUnlockRequest = RemoteEvents:WaitForChild("PlaneUnlockRequest")

-- Plane unlock: server -> client sync owned planes.
EventHub.PlaneUnlockSync = RemoteEvents:WaitForChild("PlaneUnlockSync")

-- World unlock: client -> server purchase request (placeId).
EventHub.WorldUnlockRequest = RemoteEvents:WaitForChild("WorldUnlockRequest")

-- World unlock: server -> client sync unlocked worlds ({ [placeId] = true }).
EventHub.WorldUnlockSync = RemoteEvents:WaitForChild("WorldUnlockSync")

-- Tutorial step completion: client -> server (tutorialId, stepId).
EventHub.TutorialStepDone = RemoteEvents:WaitForChild("TutorialStepDone")

-- Tutorial progress fetch: client -> server. Returns the player's saved
-- TutorialProgress table so the client can resume from the right step.
EventHub.GetTutorialProgress = RemoteEvents:WaitForChild("GetTutorialProgress")

-- World respawn: server -> client, confirms player is staying in this place.
EventHub.StayHere = RemoteEvents:WaitForChild("StayHere")

-- === Pet System Remotes ===

-- Pet inventory: equip/unequip/delete + sync.
EventHub.PetRemote = RemoteEvents:WaitForChild("PetRemote")

-- Pet inventory fetch: getAll.
EventHub.PetFunc = RemoteEvents:WaitForChild("PetFunc")

-- Egg hatching: hatch/hatchResult/hatchFail/eggInfo.
EventHub.EggRemote = RemoteEvents:WaitForChild("EggRemote")

-- Pet fusion: fuse/fuseResult.
EventHub.FuseRemote = RemoteEvents:WaitForChild("FuseRemote")

-- === BindableEvents (local, same-context signals) ===

EventHub.playerStartedFalling = LocalEvents:WaitForChild("playerStartedFalling")
EventHub.playerStartedGliding = LocalEvents:WaitForChild("playerStartedGliding")
EventHub.playerLanded          = LocalEvents:WaitForChild("playerLanded")
EventHub.showLandingScore      = LocalEvents:WaitForChild("showLandingScore")
EventHub.onWindEvent           = LocalEvents:WaitForChild("onWindEvent")
EventHub.MapConfigChanged      = LocalEvents:WaitForChild("MapConfigChanged")

-- Ring pass: fired locally when THIS player flies through a ring (after the
-- gate check). Used by the Rings tutorial's completeOn = { event = "ringPassed" }.
EventHub.ringPassed            = LocalEvents:WaitForChild("ringPassed")

-- Egg hatched: fired locally by EggController when THIS player successfully
-- hatches an egg (on a hatchResult). Used by the EggHatch tutorial's completion.
EventHub.EggHatched            = LocalEvents:WaitForChild("EggHatched")

-- Pet fusion done: fired locally by FuseController when a fusion resolves
-- (success OR a real fail where pets were consumed). Used by the PetFusion
-- tutorial's completion.
EventHub.FusionDone            = LocalEvents:WaitForChild("FusionDone")

-- World travel started: fired locally by WorldGuiController when THIS player
-- clicks GO to travel to an unlocked world (right before TravelRequest is
-- sent to the server). Used by the MapVisit tutorial's completion.
EventHub.WorldTravelStarted    = LocalEvents:WaitForChild("WorldTravelStarted")

return EventHub
