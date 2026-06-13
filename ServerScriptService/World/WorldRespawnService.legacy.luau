--[[
	WorldRespawnService (ServerScriptService.World)
	Redirects rejoining players back to the place they were last in.
	If a player arrived via the bus (intentional travel), just updates LastPlaceId.
]]

local Players             = game:GetService("Players")
local TeleportService     = game:GetService("TeleportService")
local RunService          = game:GetService("RunService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DataManager = require(ServerScriptService.Data.DataManager)
local EventHub    = require(ReplicatedStorage:WaitForChild("EventHub"))

-- Track whether each player arrived via intentional bus travel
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
		-- Player is in the right place — save and unblock loading screen
		profile.Data.LastPlaceId = game.PlaceId
		EventHub.StayHere:FireClient(player)
	elseif not RunService:IsStudio() then
		-- Player rejoined the wrong place — redirect them (loading screen stays up)
		local options = Instance.new("TeleportOptions")
		options:SetTeleportData({ fromBus = true })
		pcall(function()
			TeleportService:TeleportAsync(lastPlaceId, { player }, options)
		end)
	else
		-- In Studio — skip redirect, just update and unblock
		profile.Data.LastPlaceId = game.PlaceId
		EventHub.StayHere:FireClient(player)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	arrivedViaBus[player] = nil
end)