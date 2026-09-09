local CameraShakeModule = {}
local RunService = game:GetService("RunService")
local Players    = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local altitudeConfig = require(ReplicatedStorage.Config.AltitudeConfig)
local localPlayer = Players.LocalPlayer

local SUBTLE_AMPLITUDE = 0.1
local SUBTLE_FREQUENCY = 30

local BIG_AMPLITUDE    = 0.5
local BIG_FREQUENCY    = 50

local function getHeightThreshold()
	return altitudeConfig.CameraMassiveShakeHeight
end

local SMOOTHNESS       = 0.5

local FADE_OUT_TIME    = 0.5

local mainConnection = nil
local fadeConnection = nil
local activeHumanoid = nil
local activeRoot     = nil

local function computeOffset(amplitude, frequency)
	local t = tick()
	local x = (math.sin(t * frequency)       + math.noise(t * frequency * 0.3, 0, 0)) * amplitude * 0.5
	local y = (math.cos(t * frequency * 1.3) + math.noise(0, t * frequency * 0.3, 0)) * amplitude * 0.5
	local z = math.noise(0, 0, t * frequency * 0.3) * amplitude * 0.3
	return Vector3.new(x, y, z)
end

function CameraShakeModule.SubtleShake(humanoid)
	if not humanoid or not humanoid.Parent then return end
	local target = computeOffset(SUBTLE_AMPLITUDE, SUBTLE_FREQUENCY)
	humanoid.CameraOffset = humanoid.CameraOffset:Lerp(target, SMOOTHNESS)
end

function CameraShakeModule.BigShake(humanoid)
	if not humanoid or not humanoid.Parent then return end
	local target = computeOffset(BIG_AMPLITUDE, BIG_FREQUENCY)
	humanoid.CameraOffset = humanoid.CameraOffset:Lerp(target, SMOOTHNESS)
end

function CameraShakeModule.StartEffect()
	CameraShakeModule.StopEffect()

	local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
	activeHumanoid = character:WaitForChild("Humanoid")
	activeRoot     = character:WaitForChild("HumanoidRootPart")

	print("[SkyDiveCameraShake] StartEffect running. Humanoid:", activeHumanoid.Name, "Root:", activeRoot.Name)

	mainConnection = RunService.RenderStepped:Connect(function()
		if not activeRoot or not activeRoot.Parent then
			CameraShakeModule.StopEffect()
			return
		end

		local height = activeRoot.Position.Y
		if height <= getHeightThreshold() then
			CameraShakeModule.BigShake(activeHumanoid)
		else
			CameraShakeModule.SubtleShake(activeHumanoid)
		end
	end)
end

function CameraShakeModule.StopEffect()
	if mainConnection then
		mainConnection:Disconnect()
		mainConnection = nil
	end
	if fadeConnection then
		fadeConnection:Disconnect()
		fadeConnection = nil
	end

	local humanoid = activeHumanoid
	local root     = activeRoot
	activeHumanoid = nil
	activeRoot     = nil

	if humanoid and humanoid.Parent then
		local startAmplitude = SUBTLE_AMPLITUDE
		local startFrequency = SUBTLE_FREQUENCY
		if root and root.Parent and root.Position.Y <= getHeightThreshold() then
			startAmplitude = BIG_AMPLITUDE
			startFrequency = BIG_FREQUENCY
		end

		local startTime = tick()

		fadeConnection = RunService.RenderStepped:Connect(function()
			if not humanoid.Parent then
				if fadeConnection then fadeConnection:Disconnect() end
				fadeConnection = nil
				return
			end

			local progress = math.min((tick() - startTime) / FADE_OUT_TIME, 1)
			local eased = 1 - (1 - progress) ^ 3
			local remainingIntensity = 1 - eased

			local fadeAmplitude = startAmplitude * remainingIntensity
			local target = computeOffset(fadeAmplitude, startFrequency)
			humanoid.CameraOffset = humanoid.CameraOffset:Lerp(target, SMOOTHNESS)

			if progress >= 1 then
				humanoid.CameraOffset = Vector3.new(0, 0, 0)
				fadeConnection:Disconnect()
				fadeConnection = nil
			end
		end)
	end
end

return CameraShakeModule
