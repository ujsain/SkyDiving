local Players             = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")

local DataManager = require(ServerScriptService.Data.DataManager)
local EventHub    = require(ReplicatedStorage.EventHub)

local TrophyService = {}

local COOLDOWN = 5
local lastClaim: { [Player]: number } = {}

function TrophyService.Award(player: Player): boolean
	local now = tick()
	if lastClaim[player] and (now - lastClaim[player]) < COOLDOWN then
		return false
	end

	local profile = DataManager.GetProfile(player)
	if not profile then return false end

	lastClaim[player] = now
	profile.Data.Trophies = (profile.Data.Trophies or 0) + 1
	player:SetAttribute("Trophies", profile.Data.Trophies)
	return true
end

function TrophyService.Init()
	EventHub.TrophyRemote.OnServerEvent:Connect(function(player)
		TrophyService.Award(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastClaim[player] = nil
	end)
end

return TrophyService
