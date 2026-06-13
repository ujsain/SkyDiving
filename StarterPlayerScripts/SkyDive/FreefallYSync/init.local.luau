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

-- SkipGui shown -> stop faking
-- Disabled: the Skip feature (SkipController) is currently turned off and
-- SkipGui is never created, so WaitForChild here yielded forever.
-- StopFaking already runs on playerStartedGliding / playerLanded above,
-- so nothing is lost. Re-enable this block when SkipGui comes back.
--[[
local playerGui = localPlayer:WaitForChild("PlayerGui")
local skipGui = playerGui:WaitForChild("SkipGui")

skipGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if skipGui.Enabled then
		FakeSync.StopFaking()
	end
end)
--]]