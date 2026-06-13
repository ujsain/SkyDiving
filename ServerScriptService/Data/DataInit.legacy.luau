--[[
	DataInit (ServerScriptService.Data.DataInit)

	Thin bootstrap script. Requires all data services and kicks off
	their Init() methods. No business logic lives here.

	Execution order matters:
	  1. DataManager.Init()    — starts profile sessions, fires ProfileReady
	  2. Service.Init() calls  — each hooks ProfileReady / remotes
	  3. Score remote wired    — simple one-liner, lives here to stay visible
]]--

local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DataManager     = require(ServerScriptService.Data.DataManager)
local CoinService     = require(ServerScriptService.Data.CoinService)
local TrophyService   = require(ServerScriptService.Data.TrophyService)
local TutorialService = require(ServerScriptService.Data.TutorialService)
local ShopService     = require(ServerScriptService.Data.ShopService)
local PlaneUnlockService = require(ServerScriptService.Data.PlaneUnlockService)
local WorldUnlockService = require(ServerScriptService.Data.WorldUnlockService)
local EventHub        = require(ReplicatedStorage.EventHub)

-- Pet system services
local PetService        = require(ServerScriptService.Data.PetSystem.PetService)
local EggService        = require(ServerScriptService.Data.PetSystem.EggService)
local MultiplierService = require(ServerScriptService.Data.PetSystem.MultiplierService)
local FuseService       = require(ServerScriptService.Data.PetSystem.FuseService)

-- Analytics
local JumpTrackerService = require(ServerScriptService.Analytics.JumpTrackerService)

-- 1. Services register their ProfileReady listeners before DataManager
--    starts loading profiles, so no player is missed.
CoinService.Init()
TrophyService.Init()
TutorialService.Init()
ShopService.Init()
PlaneUnlockService.Init()
WorldUnlockService.Init()

-- Pet system
PetService.Init()
EggService.Init()
MultiplierService.Init()
FuseService.Init()

-- Analytics
JumpTrackerService.Init()

-- 2. Now start the profile lifecycle (fires ProfileReady per player).
DataManager.Init()

-- 3. Score submissions — thin pass-through, no extra service needed.
EventHub.RecordScore.OnServerEvent:Connect(function(player, score, position)
	print("[DataInit] RecordScore fired by", player.Name, "score=", score, "position=", position)
	DataManager.RecordBestScore(player, score, position)
end)

-- 4. Jump tracking — BroadcastScore fires on EVERY landing (unlike RecordScore
--    which only fires on new personal bests). Piggyback on it for TotalScore/TotalJumps.
EventHub.BroadcastScore.OnServerEvent:Connect(function(player, score, label, colorArr)
	print("[DataInit] BroadcastScore fired by", player.Name, "score=", score)
	DataManager.RecordJump(player, score)
	JumpTrackerService.CloseJump(player, score)
end)
