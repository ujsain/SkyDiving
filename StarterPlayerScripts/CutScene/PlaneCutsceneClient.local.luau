-- PlaneCutsceneClient
-- Listens for the CutsceneFade remote and fades the screen
-- using the shared ScreenFade module.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ScreenFade = require(script.Parent:WaitForChild("ScreenFade"))
local EventHub   = require(ReplicatedStorage:WaitForChild("EventHub"))
local remote     = EventHub.CutsceneFade

remote.OnClientEvent:Connect(function(action)
	if action == "in" then
		ScreenFade:FadeIn()
	elseif action == "out" then
		ScreenFade:FadeOut()
	end
end)