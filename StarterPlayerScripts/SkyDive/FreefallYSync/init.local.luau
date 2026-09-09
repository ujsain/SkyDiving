local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FakeSync = require(script:WaitForChild("FakePositionSync"))
local localPlayer = Players.LocalPlayer

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local planeThrewPlayer = EventHub.PlaneThrewPlayer
local playerStartedGliding = EventHub.playerStartedGliding
local playerLanded = EventHub.playerLanded

planeThrewPlayer.OnClientEvent:Connect(function(participantIds)
	if not participantIds then return end
	FakeSync.StartFaking(participantIds)
end)

playerStartedGliding.Event:Connect(function()
	FakeSync.StopFaking()
end)

playerLanded.Event:Connect(function()
	FakeSync.StopFaking()
end)
