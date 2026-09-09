local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local CollectionService  = game:GetService("CollectionService")
local TweenService       = game:GetService("TweenService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")

local PlaneConfig   = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))
local SoundEffects  = require(script.Parent.Parent.Effects.Sounds.SoundEffects)
local TAG           = PlaneConfig.TAG
local DEFAULT_RANGE = PlaneConfig.TRIGGER_RANGE
local STATE_ATTR    = PlaneConfig.PLANE_STATE_ATTR

local player = Players.LocalPlayer

local IDLE_TRANSPARENCY = 0.65
local GLOW_TRANSPARENCY = 0.15
local TWEEN_IN  = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_OUT = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local activeCircles = {}
local circleTweens = {}

local function getRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function getConfigValue(plane, name, default)
	local config = plane:FindFirstChild("Configuration")
	if not config then return default end
	local val = config:FindFirstChild(name)
	if not val or not val:IsA("NumberValue") then return default end
	return val.Value
end

local function getTriggerRange(plane)
	local v = getConfigValue(plane, "TriggerRange", DEFAULT_RANGE)
	return (v > 0) and v or DEFAULT_RANGE
end

local function refPosition(plane)
	local core = plane:FindFirstChild("Core", true)
	if core and core:IsA("BasePart") then return core.Position end
	if plane:IsA("Model") then return plane:GetPivot().Position end
	return Vector3.zero
end

local function setMeshEffects(circle, enabled)
	local mesh = circle:FindFirstChild("Mesh")
	if not mesh then return end

	for _, child in ipairs(mesh:GetChildren()) do
		if child:IsA("ParticleEmitter") or child:IsA("PointLight") then
			child.Enabled = enabled
		end
	end
end

local function activateCircle(circle)
	if activeCircles[circle] then return end
	activeCircles[circle] = true

	--SoundEffects.Play("RING_SHINE_SOUND_ID") -- TODO: replace with ring shine sound ID

	local mesh = circle:FindFirstChild("Mesh")
	if mesh and mesh:IsA("MeshPart") then
		local tween = TweenService:Create(mesh, TWEEN_IN, { Transparency = GLOW_TRANSPARENCY })
		circleTweens[circle] = tween
		tween:Play()
		setMeshEffects(circle, true)
	else
		local tween = TweenService:Create(circle, TWEEN_IN, { Transparency = GLOW_TRANSPARENCY })
		circleTweens[circle] = tween
		tween:Play()
	end
end

local function deactivateCircle(circle)
	if not activeCircles[circle] then return end
	activeCircles[circle] = nil

	local mesh = circle:FindFirstChild("Mesh")
	if mesh and mesh:IsA("MeshPart") then
		local tween = TweenService:Create(mesh, TWEEN_OUT, { Transparency = IDLE_TRANSPARENCY })
		circleTweens[circle] = tween
		tween:Play()
		setMeshEffects(circle, false)
	else
		local tween = TweenService:Create(circle, TWEEN_OUT, { Transparency = IDLE_TRANSPARENCY })
		circleTweens[circle] = tween
		tween:Play()
	end
end

local function hideCircle(circle)
	activeCircles[circle] = nil

	local tween = circleTweens[circle]
	if tween then
		tween:Cancel()
		circleTweens[circle] = nil
	end

	local mesh = circle:FindFirstChild("Mesh")
	if mesh and mesh:IsA("MeshPart") then
		mesh.Transparency = 1
		setMeshEffects(circle, false)
	else
		circle.Transparency = 1
	end
end

RunService.Heartbeat:Connect(function()
	local root = getRoot()
	if not root then return end

	for _, plane in ipairs(CollectionService:GetTagged(TAG)) do
		local circle = plane:FindFirstChild("RangeCircle")
		if not circle then continue end

		if plane:GetAttribute(STATE_ATTR) == "InAir" then
			hideCircle(circle)
			continue
		end

		local range = getTriggerRange(plane)
		local dist  = (refPosition(plane) - root.Position).Magnitude

		if dist <= range then
			activateCircle(circle)
		else
			deactivateCircle(circle)
		end
	end
end)
