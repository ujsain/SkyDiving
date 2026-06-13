-- WindEffect
-- Simple continuous wind that blows from one fixed direction the entire time
-- the glider is open. Direction is picked once on start; the player is gently
-- pushed sideways every frame until they land.
--
-- TUTORIAL GATE: wind is suppressed until the player has completed both the
-- Skydive and Rings tutorials (Tutorial_Rings_Done attribute = true).
-- This mirrors the same pattern used in RingPassClient to hide rings during
-- the Skydive tutorial. Once Tutorial_Rings_Done flips true the next glide
-- session will have full wind — no respawn needed.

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
local pushStrength   = 0  -- randomised once per glide session
local windDir        = Vector3.zero
local inFastZone     = false  -- tracks which zone we're in to avoid spamming SetSpawnRate

-- Returns true only when both prerequisite tutorials are done.
-- Wind tutorial is order 3; it must not blow during tutorials 1 or 2.
local function windEnabled()
	local player = Players.LocalPlayer
	return player:GetAttribute("Tutorial_Rings_Done") == true
end

function WindEffect.start(config)
	WindEffect.stop()

	-- Suppress wind entirely while tutorial 1 or 2 is still in progress.
	if not windEnabled() then return end

	local resistance = (config and config.WindResistance) or 0.3
	pushMultiplier = 1 - math.clamp(resistance, 0, 1)

	-- Pick one direction + random strength for the entire glide session
	windDir      = WindDirection.pick()
	pushStrength = WindConfig.MinPushStrength
		+ math.random() * (WindConfig.MaxPushStrength - WindConfig.MinPushStrength)
	active       = true

	-- Fire event so the GUI shows the wind arrow
	onWindEvent:Fire("active", windDir, pushStrength)

	-- Start continuous visuals (wind lines + foliage shake)
	WindControllerEffect.SetWindDirection(windDir)
	WindControllerEffect.StartWind()

	-- Set initial particle density based on distance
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

	-- Pick strength and update particles based on distance to LandingZone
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

	-- Return a continuous velocity bias (studs/sec, NOT scaled by dt).
	-- GliderController multiplies by dt and applies as CFrame displacement.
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