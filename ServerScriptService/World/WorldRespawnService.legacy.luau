local Players             = game:GetService("Players")
local TeleportService     = game:GetService("TeleportService")
local RunService          = game:GetService("RunService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DataManager = require(ServerScriptService.Data.DataManager)
local EventHub    = require(ReplicatedStorage:WaitForChild("EventHub"))

local arrivedViaBus: { [Player]: boolean } = {}

Players.PlayerAdded:Connect(function(player)
	local joinData     = player:GetJoinData()
	local teleportData = joinData.TeleportData
	arrivedViaBus[player] = type(teleportData) == "table" and teleportData.fromBus == true
end)

DataManager.ProfileReady:Connect(function(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then return end

	local fromBus     = arrivedViaBus[player]
	local lastPlaceId = profile.Data.LastPlaceId or 0

	if fromBus or lastPlaceId == 0 or lastPlaceId == game.PlaceId then
		profile.Data.LastPlaceId = game.PlaceId
		EventHub.StayHere:FireClient(player)
	elseif not RunService:IsStudio() then
		local options = Instance.new("TeleportOptions")
		options:SetTeleportData({ fromBus = true })
		pcall(function()
			TeleportService:TeleportAsync(lastPlaceId, { player }, options)
		end)
	else
		profile.Data.LastPlaceId = game.PlaceId
		EventHub.StayHere:FireClient(player)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	arrivedViaBus[player] = nil
end)
