-- DivingEffects
-- Listens to EventHub and drives all freefall visual effects.

local SpeedLineEffect      = require(script.Parent:WaitForChild("SpeedLineEffect"))
local skyDiveCameraShake    = require(script.Parent:WaitForChild("SkyDiveCameraShake"))
local cameraFOVEffect       = require(script.Parent:WaitForChild("CameraFOVEffect"))
local skyDiveParticleEffect = require(script.Parent:WaitForChild("SkyDiveParticleEffect"))

-- Game events
local EventHub = require(game.ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedFalling = EventHub.playerStartedFalling
local playerStartedGliding = EventHub.playerStartedGliding
local playerLanded          = EventHub.playerLanded

-- Wire events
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
	-- Stop ALL four effects, not just speed lines + shake. Normally the
	-- player goes freefall -> glider -> land, so playerStartedGliding
	-- has already stopped FOV + particles by the time this fires. But
	-- a skip in pure freefall (no glider) goes straight from falling to
	-- landed and would otherwise leave particles + FOV stuck on.
	-- Stop calls are idempotent, so this is also safe in the normal path.
	SpeedLineEffect.Stop()
	skyDiveCameraShake.StopEffect()
	cameraFOVEffect.StopEffect()
	skyDiveParticleEffect.StopEffect()
end)

--SpeedLineEffect.Start()
