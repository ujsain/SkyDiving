--[[
	CameraRotator (TutorialV2.Tutorials.Skydive.CameraRotator)

	Ported from the old SkyDiveTutorialCameraEffect.CameraRotatorTowardsTarget.
	During freefall, gently turns the camera to face the landing podium without
	stealing control -- any camera or movement input cancels the auto-face until
	the player goes hands-off again.

	DIFFERENCE FROM OLD: the old version had its own init() that connected to
	playerStartedFalling/Gliding/Landed AND gated itself on the
	Tutorial_Skydive_Done attribute. Here the Skydive tutorial module owns the
	lifecycle: it calls start()/stop() directly and only while the Skydive
	tutorial is actually the active (incomplete) tutorial, so the attribute gate
	is no longer needed.

	API:
	  CameraRotator.start()
	  CameraRotator.stop()

	SAFETY GATE: start() is a no-op once the player has finished the Skydive
	tutorial (Tutorial_Skydive_Done attribute == true). The Skydive module only
	calls start() while the tutorial is active anyway, but this guard makes the
	rotator correct by construction regardless of caller -- so it can never
	hijack the camera on a post-tutorial freefall.
]]--

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LandingZone = require(ReplicatedStorage:WaitForChild("LandingZone"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- Tunables (identical to the old module)
local FOCUS_HEIGHT   = 2
local DEFAULT_DIST   = 14
local MIN_DIST       = 8
local MAX_DIST       = 30
local ZOOM_STEP      = 2
local MIN_PITCH      = math.rad(-80)
local MAX_PITCH      = math.rad(80)
local FACE_MIN_PITCH = math.rad(-70)
local MOUSE_SENS     = 0.0045
local GAMEPAD_SPEED  = 2.2
local GAMEPAD_DEADZONE = 0.12
local INVERT_X       = -1
local INVERT_Y       = -1
local IDLE_DELAY     = 0.7
local BLEND_TAU      = 0.35
local RENDER_NAME    = "TutorialV2_CameraRotator"
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 1

local CameraRotator = {}

-- Once the whole Skydive tutorial is done, the camera assist retires for good.
-- A nil/absent attribute (new player, mid-tutorial) counts as "still active".
local GATE_ATTR = "Tutorial_Skydive_Done"
local function skydiveTutorialActive(): boolean
	return player:GetAttribute(GATE_ATTR) ~= true
end

local running        = false
local yaw            = 0
local pitch          = 0
local distance       = DEFAULT_DIST
local lastInputClock = 0
local rmbDown        = false
local thumb2         = Vector2.zero
local prevCameraType = nil
local inputConns     = {}

local function getParts()
	local char = player.Character
	if not char then return nil, nil end
	return char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
end

local function shortestAngle(from, to)
	return ((to - from + math.pi) % (2 * math.pi)) - math.pi
end

local function lookToAngles(look)
	local p = math.asin(math.clamp(look.Y, -1, 1))
	local y = math.atan2(-look.X, -look.Z)
	return y, p
end

local function markInput()
	lastInputClock = os.clock()
end

local function applyDrag(delta)
	yaw   = yaw + delta.X * MOUSE_SENS * INVERT_X
	pitch = math.clamp(pitch + delta.Y * MOUSE_SENS * INVERT_Y, MIN_PITCH, MAX_PITCH)
	markInput()
end

local function onRenderStep(dt)
	local hrp, humanoid = getParts()
	if not hrp then
		CameraRotator.stop()
		return
	end

	local focus = hrp.Position + Vector3.new(0, FOCUS_HEIGHT, 0)

	if thumb2.Magnitude > GAMEPAD_DEADZONE then
		yaw   = yaw + thumb2.X * GAMEPAD_SPEED * dt * INVERT_X
		pitch = math.clamp(pitch + thumb2.Y * GAMEPAD_SPEED * dt * INVERT_Y, MIN_PITCH, MAX_PITCH)
		markInput()
	end

	local moving = (humanoid ~= nil) and (humanoid.MoveDirection.Magnitude > 0)
	if moving then
		markInput()
	end

	local idleFacing = (os.clock() - lastInputClock) > IDLE_DELAY
	if idleFacing then
		local targetPos = LandingZone.getPosition()
		if targetPos then
			local look = targetPos - focus
			if look.Magnitude > 1e-3 then
				local tYaw, tPitch = lookToAngles(look.Unit)
				tPitch = math.clamp(tPitch, FACE_MIN_PITCH, MAX_PITCH)
				local a = 1 - math.exp(-dt / BLEND_TAU)
				yaw   = yaw + shortestAngle(yaw, tYaw) * a
				pitch = pitch + (tPitch - pitch) * a
			end
		end
	end

	local lookDir = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0).LookVector
	local camPos  = focus - lookDir * distance
	local cf      = CFrame.lookAt(camPos, focus)

	if humanoid then
		cf = cf * CFrame.new(humanoid.CameraOffset)
	end

	camera.CFrame = cf
end

local function connectInput()
	table.insert(inputConns, UserInputService.InputBegan:Connect(function(input, gpe)
		if gpe then return end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			rmbDown = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end))

	table.insert(inputConns, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			rmbDown = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		elseif input.UserInputType == Enum.UserInputType.Gamepad1
			and input.KeyCode == Enum.KeyCode.Thumbstick2 then
			thumb2 = Vector2.zero
		end
	end))

	table.insert(inputConns, UserInputService.InputChanged:Connect(function(input, gpe)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			if rmbDown then
				applyDrag(input.Delta)
			end
		elseif input.UserInputType == Enum.UserInputType.Touch then
			if gpe then return end
			applyDrag(input.Delta)
		elseif input.UserInputType == Enum.UserInputType.MouseWheel then
			distance = math.clamp(distance - input.Position.Z * ZOOM_STEP, MIN_DIST, MAX_DIST)
			markInput()
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			thumb2 = Vector2.new(input.Position.X, input.Position.Y)
		end
	end))
end

local function disconnectInput()
	for _, conn in ipairs(inputConns) do conn:Disconnect() end
	table.clear(inputConns)
	rmbDown = false
	thumb2  = Vector2.zero
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

function CameraRotator.start()
	if running then return end
	if not skydiveTutorialActive() then return end   -- retired: leave camera alone

	local hrp = getParts()
	if not hrp then return end

	camera = workspace.CurrentCamera

	local focus = hrp.Position + Vector3.new(0, FOCUS_HEIGHT, 0)
	yaw, pitch = lookToAngles(camera.CFrame.LookVector)
	local d = (focus - camera.CFrame.Position).Magnitude
	distance = (d >= MIN_DIST and d <= MAX_DIST) and d or DEFAULT_DIST
	lastInputClock = 0

	prevCameraType = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable

	running = true
	connectInput()
	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, onRenderStep)
end

function CameraRotator.stop()
	if not running then return end
	running = false

	pcall(function() RunService:UnbindFromRenderStep(RENDER_NAME) end)
	disconnectInput()

	camera = workspace.CurrentCamera
	camera.CameraType = prevCameraType or Enum.CameraType.Custom
	prevCameraType = nil
end

return CameraRotator
