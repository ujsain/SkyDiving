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

local PetService        = require(ServerScriptService.Data.PetSystem.PetService)
local EggService        = require(ServerScriptService.Data.PetSystem.EggService)
local MultiplierService = require(ServerScriptService.Data.PetSystem.MultiplierService)
local FuseService       = require(ServerScriptService.Data.PetSystem.FuseService)

local JumpTrackerService = require(ServerScriptService.Analytics.JumpTrackerService)

CoinService.Init()
TrophyService.Init()
TutorialService.Init()
ShopService.Init()
PlaneUnlockService.Init()
WorldUnlockService.Init()

PetService.Init()
EggService.Init()
MultiplierService.Init()
FuseService.Init()

JumpTrackerService.Init()

DataManager.Init()

EventHub.RecordScore.OnServerEvent:Connect(function(player, score, position)
	print("[DataInit] RecordScore fired by", player.Name, "score=", score, "position=", position)
	DataManager.RecordBestScore(player, score, position)
end)

EventHub.BroadcastScore.OnServerEvent:Connect(function(player, score, label, colorArr)
	print("[DataInit] BroadcastScore fired by", player.Name, "score=", score)
	DataManager.RecordJump(player, score)
	JumpTrackerService.CloseJump(player, score)
end)
