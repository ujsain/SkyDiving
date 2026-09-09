local TweenService = game:GetService("TweenService")
local Workspace    = game:GetService("Workspace")

local CameraFOVEffect = {}

local DEFAULT_FOV = 70
local FALLING_FOV = 85
local TWEEN_TIME  = 2

local activeTween = nil

local function getCamera()
	return Workspace.CurrentCamera
end

local function tweenFOV(target)
	local camera = getCamera()
	if not camera then return end

	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	local info = TweenInfo.new(
		TWEEN_TIME,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.Out
	)

	activeTween = TweenService:Create(camera, info, { FieldOfView = target })
	activeTween:Play()
end

function CameraFOVEffect.StartEffect()
	tweenFOV(FALLING_FOV)
end

function CameraFOVEffect.StopEffect()
	tweenFOV(DEFAULT_FOV)
end

return CameraFOVEffect
