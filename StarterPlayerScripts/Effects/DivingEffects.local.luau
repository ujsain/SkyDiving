local SpeedLineEffect      = require(script.Parent:WaitForChild("SpeedLineEffect"))
local skyDiveCameraShake    = require(script.Parent:WaitForChild("SkyDiveCameraShake"))
local cameraFOVEffect       = require(script.Parent:WaitForChild("CameraFOVEffect"))
local skyDiveParticleEffect = require(script.Parent:WaitForChild("SkyDiveParticleEffect"))

local EventHub = require(game.ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedFalling = EventHub.playerStartedFalling
local playerStartedGliding = EventHub.playerStartedGliding
local playerLanded          = EventHub.playerLanded

playerStartedFalling.Event:Connect(function()
	SpeedLineEffect.Start()
	skyDiveCameraShake.StartEffect()
	cameraFOVEffect.StartEffect()
	skyDiveParticleEffect.StartEffect()
end)

playerStartedGliding.Event:Connect(function()
	SpeedLineEffect.Stop()
	skyDiveCameraShake.StopEffect()
	cameraFOVEffect.StopEffect()
	skyDiveParticleEffect.StopEffect()
end)

playerLanded.Event:Connect(function()
	SpeedLineEffect.Stop()
	skyDiveCameraShake.StopEffect()
	cameraFOVEffect.StopEffect()
	skyDiveParticleEffect.StopEffect()
end)
