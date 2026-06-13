-- SkydiveOrientation
-- Child module of SkydiveController. Controls body tilt (pitch + roll) during freefall.
--
-- While active:
--   * Takes over yaw from Humanoid.AutoRotate so the character faces the camera.
--   * Reads Humanoid.MoveDirection (decomposed against a camera-flat basis)
--     and tilts the HumanoidRootPart:
--        W (forward)  -> pitch forward  (head-down dive)
--        S (backward) -> pitch backward (head-up brake)
--        A (left)     -> roll left      (left shoulder down)
--        D (right)    -> roll right     (right shoulder down)
--   * Pitch and roll are clamped by MaxPitch / MaxRoll and smoothly interpolated
--     toward the input via TiltResponse (rad/s).
--
-- Stop() snaps the root back to upright (yaw-only) and restores Humanoid.AutoRotate,
-- so the humanoid takes over cleanly after landing.
--
-- Public API:
--   SkydiveOrientation.new(character)
--   :Start() / :Stop()
--   :IsRunning()
--   :Destroy()

local RunService = game:GetService("RunService")

local SkydiveOrientation = {}
SkydiveOrientation.__index = SkydiveOrientation

local DEFAULTS = {
	MaxPitch       = math.rad(35),  -- head-down / head-up cap
	MaxRoll        = math.rad(40),  -- left / right bank cap
	TiltSmoothTime = 0.35,          -- seconds; higher = slower, smoother tilt (try 0.2 snappy, 0.5 floaty)
}

-- ------------------------------------------------------------------ helpers
-- Exponential smoothing: eases in AND out, frame-rate independent.
-- smoothTime is a time constant (seconds) -- after ~smoothTime we're ~63% there,
-- after ~3*smoothTime we're effectively at the target.
local function smoothAngle(current, target, smoothTime, dt)
	if smoothTime <= 0 then return target end
	local alpha = 1 - math.exp(-dt / smoothTime)
	return current + (target - current) * alpha
end

-- ------------------------------------------------------------------ construction
function SkydiveOrientation.new(character)
	assert(typeof(character) == "Instance", "SkydiveOrientation.new expects a character Instance")
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")

	local self = setmetatable({}, SkydiveOrientation)
	self.Character = character
	self.Humanoid  = humanoid
	self.RootPart  = rootPart

	for k, v in pairs(DEFAULTS) do self[k] = v end

	self._running        = false
	self._updateConn     = nil
	self._attachment     = nil
	self._align          = nil
	self._savedAutoRotate = nil
	self._currentPitch   = 0
	self._currentRoll    = 0

	return self
end

-- ------------------------------------------------------------------ constraints
function SkydiveOrientation:_buildConstraints()
	local att = Instance.new("Attachment")
	att.Name = "SkydiveOrientationAttachment"
	att.Parent = self.RootPart

	local ao = Instance.new("AlignOrientation")
	ao.Name = "SkydiveOrientationAlign"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = true  -- snap to our CFrame; we do our own smoothing
	ao.Parent = self.RootPart

	self._attachment = att
	self._align      = ao
end

function SkydiveOrientation:_destroyConstraints()
	if self._align      then self._align:Destroy();      self._align = nil      end
	if self._attachment then self._attachment:Destroy(); self._attachment = nil end
end

-- ------------------------------------------------------------------ lifecycle
function SkydiveOrientation:Start()
	if self._running then return end
	self._running = true

	self._savedAutoRotate = self.Humanoid.AutoRotate
	self.Humanoid.AutoRotate = false

	self._currentPitch = 0
	self._currentRoll  = 0

	self:_buildConstraints()

	self._updateConn = RunService.Heartbeat:Connect(function(dt)
		self:_update(dt)
	end)
end

function SkydiveOrientation:Stop()
	if not self._running then return end
	self._running = false

	if self._updateConn then
		self._updateConn:Disconnect()
		self._updateConn = nil
	end

	-- Snap to upright (yaw-only) so Humanoid.AutoRotate takes over cleanly
	local rp = self.RootPart
	if rp and rp.Parent then
		local look = rp.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 1e-4 then
			flat = flat.Unit
			rp.CFrame = CFrame.lookAt(rp.Position, rp.Position + flat)
		end
	end

	self:_destroyConstraints()

	if self._savedAutoRotate ~= nil and self.Humanoid and self.Humanoid.Parent then
		self.Humanoid.AutoRotate = self._savedAutoRotate
	end
	self._savedAutoRotate = nil
end

function SkydiveOrientation:IsRunning() return self._running end

-- ------------------------------------------------------------------ per-frame update
function SkydiveOrientation:_update(dt)
	local rp = self.RootPart
	if not rp or not rp.Parent then return end
	local align = self._align
	if not align then return end

	-- Camera-flat basis: points where the camera looks, no pitch/roll baked in.
	local camera = workspace.CurrentCamera
	local flat
	if camera then
		local camLook = camera.CFrame.LookVector
		flat = Vector3.new(camLook.X, 0, camLook.Z)
	end
	if not flat or flat.Magnitude < 1e-4 then
		-- Fallback: use root's own yaw if camera is straight up/down
		local rLook = rp.CFrame.LookVector
		flat = Vector3.new(rLook.X, 0, rLook.Z)
		if flat.Magnitude < 1e-4 then return end
	end
	flat = flat.Unit

	local baseCF = CFrame.lookAt(rp.Position, rp.Position + flat)

	-- Decompose input against the camera-flat basis.
	local moveDir = self.Humanoid.MoveDirection
	local forwardAmount = moveDir:Dot(baseCF.LookVector)   -- +1 forward, -1 back
	local rightAmount   = moveDir:Dot(baseCF.RightVector)  -- +1 right,   -1 left

	-- Input -> target tilt.
	--   W (forwardAmount > 0) -> pitch forward (head-down) -> negative pitch around local X
	--   D (rightAmount   > 0) -> bank right (right shoulder down) -> negative roll around local Z
	local targetPitch = -forwardAmount * self.MaxPitch
	local targetRoll  = -rightAmount   * self.MaxRoll

	self._currentPitch = smoothAngle(self._currentPitch, targetPitch, self.TiltSmoothTime, dt)
	self._currentRoll  = smoothAngle(self._currentRoll,  targetRoll,  self.TiltSmoothTime, dt)

	align.CFrame = baseCF * CFrame.Angles(self._currentPitch, 0, self._currentRoll)
end

-- ------------------------------------------------------------------ cleanup
function SkydiveOrientation:Destroy()
	self:Stop()
end

return SkydiveOrientation
