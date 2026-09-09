local Players              = game:GetService("Players")
local EventHub             = require(game.ReplicatedStorage:WaitForChild("EventHub"))
local onWindEvent          = EventHub.onWindEvent
local WindConfig           = require(game.ReplicatedStorage:WaitForChild("Config"):WaitForChild("WindConfig"))
local LandingZone          = require(game.ReplicatedStorage:WaitForChild("LandingZone"))

local WindControllerEffect = require(script.WindControllerEffect)
local WindDirection        = require(script.WindDirection)

local WindEffect = {}

local active         = false
local pushMultiplier = 0
local pushStrength   = 0
local windDir        = Vector3.zero
local inFastZone     = false

local function windEnabled()
	local player = Players.LocalPlayer
	return player:GetAttribute("Tutorial_Rings_Done") == true
end

function WindEffect.start(config)
	WindEffect.stop()

	if not windEnabled() then return end

	local resistance = (config and config.WindResistance) or 0.3
	pushMultiplier = 1 - math.clamp(resistance, 0, 1)

	windDir      = WindDirection.pick()
	pushStrength = WindConfig.MinPushStrength
		+ math.random() * (WindConfig.MaxPushStrength - WindConfig.MinPushStrength)
	active       = true

	onWindEvent:Fire("active", windDir, pushStrength)

	WindControllerEffect.SetWindDirection(windDir)
	WindControllerEffect.StartWind()

	local dist = LandingZone.get()
	if dist and dist <= WindConfig.DistanceThreshold then
		inFastZone = true
		WindControllerEffect.SetSpawnRate(WindConfig.FastWindParticles)
	else
		inFastZone = false
		WindControllerEffect.SetSpawnRate(WindConfig.SlowWindParticles)
	end
end

function WindEffect.update(dt)
	if not active then return Vector3.zero end

	local dist = LandingZone.get()
	local strength
	if dist and dist <= WindConfig.DistanceThreshold then
		strength = pushStrength
		if not inFastZone then
			inFastZone = true
			WindControllerEffect.SetSpawnRate(WindConfig.FastWindParticles)
		end
	else
		strength = WindConfig.SlowWindStrength
		if inFastZone then
			inFastZone = false
			WindControllerEffect.SetSpawnRate(WindConfig.SlowWindParticles)
		end
	end

	return windDir * strength * pushMultiplier
end

function WindEffect.stop()
	if active then
		onWindEvent:Fire("off")
		WindControllerEffect.StopWind()
	end
	active  = false
	windDir = Vector3.zero
end

return WindEffect
