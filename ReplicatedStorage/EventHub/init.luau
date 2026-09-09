local EventHub = {}

local RemoteEvents = script:WaitForChild("RemoteEvents")
local LocalEvents  = script:WaitForChild("LocalEvents")

EventHub.RecordScore = RemoteEvents:WaitForChild("RecordScore")

EventHub.CoinRemote = RemoteEvents:WaitForChild("CoinRemote")

EventHub.TrophyRemote = RemoteEvents:WaitForChild("TrophyRemote")

EventHub.CutsceneFade = RemoteEvents:WaitForChild("CutsceneFade")

EventHub.PlaneThrewPlayer = RemoteEvents:WaitForChild("PlaneThrewPlayer")

EventHub.SetGliderEvent = RemoteEvents:WaitForChild("SetGliderEvent")

EventHub.ShopRemote = RemoteEvents:WaitForChild("ShopRemote")

EventHub.MapChanged = RemoteEvents:WaitForChild("MapChanged")

EventHub.PlayerStateChanged = RemoteEvents:WaitForChild("PlayerStateChanged")

EventHub.RequestToolEquip = RemoteEvents:WaitForChild("RequestToolEquip")

EventHub.BroadcastScore = RemoteEvents:WaitForChild("BroadcastScore")

EventHub.OpenWorldGui = RemoteEvents:WaitForChild("OpenWorldGui")

EventHub.TravelRequest = RemoteEvents:WaitForChild("TravelRequest")

EventHub.PlaneUnlockRequest = RemoteEvents:WaitForChild("PlaneUnlockRequest")

EventHub.PlaneUnlockSync = RemoteEvents:WaitForChild("PlaneUnlockSync")

EventHub.WorldUnlockRequest = RemoteEvents:WaitForChild("WorldUnlockRequest")

EventHub.WorldUnlockSync = RemoteEvents:WaitForChild("WorldUnlockSync")

EventHub.TutorialStepDone = RemoteEvents:WaitForChild("TutorialStepDone")

EventHub.GetTutorialProgress = RemoteEvents:WaitForChild("GetTutorialProgress")

EventHub.StayHere = RemoteEvents:WaitForChild("StayHere")

EventHub.PetRemote = RemoteEvents:WaitForChild("PetRemote")

EventHub.PetFunc = RemoteEvents:WaitForChild("PetFunc")

EventHub.EggRemote = RemoteEvents:WaitForChild("EggRemote")

EventHub.FuseRemote = RemoteEvents:WaitForChild("FuseRemote")

EventHub.playerStartedFalling = LocalEvents:WaitForChild("playerStartedFalling")
EventHub.playerStartedGliding = LocalEvents:WaitForChild("playerStartedGliding")
EventHub.playerLanded          = LocalEvents:WaitForChild("playerLanded")
EventHub.showLandingScore      = LocalEvents:WaitForChild("showLandingScore")
EventHub.onWindEvent           = LocalEvents:WaitForChild("onWindEvent")
EventHub.MapConfigChanged      = LocalEvents:WaitForChild("MapConfigChanged")

EventHub.ringPassed            = LocalEvents:WaitForChild("ringPassed")

EventHub.EggHatched            = LocalEvents:WaitForChild("EggHatched")

EventHub.FusionDone            = LocalEvents:WaitForChild("FusionDone")

EventHub.WorldTravelStarted    = LocalEvents:WaitForChild("WorldTravelStarted")

return EventHub
