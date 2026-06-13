-- GliderOrientation
-- Local copy of the skydive's body-tilt module, owned by GliderController.
-- Same logic, separate instance -- gliders shouldn't reach into skydive's
-- internals, and keeping our own copy lets glider tilt diverge from skydive
-- tilt later (e.g. larger MaxRoll for sharper banking) without touching the
-- skydive code.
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
--     toward the input via TiltSmoothTime.
--
-- Stop() snaps the root back to upright (yaw-only) and restores Humanoid.AutoRotate,
-- so the humanoid takes over cleanly after gliding ends.
--
-- Public API:
--   GliderOrientation.new(character)
--   :Start() / :Stop()
--   :IsRunning()
--   :Destroy()

local RunService = game:GetService("RunService")

local GliderOrientation = {}
GliderOrientation.__index = GliderOrientation

local DEFAULTS = {
	TiltAngle = 35,   -- max tilt in DEGREES (applies to both pitch and roll)
	TiltAccel = 120,  -- DEGREES PER SECOND toward target tilt

	-- Humanoid.WalkSpeed to use WHILE gliding. The player's real horizontal
	-- authority in the air scales with WalkSpeed, so THIS is what decides how
	-- well they can fight the wind into the podium -- not the glider's own
	-- HorizontalSpeed. We save the walking WalkSpeed on Start() and restore it
	-- on Stop(), so ground walking keeps its normal (higher) speed and only the
	-- glide feels this value. Tune relative to wind: keep it BELOW MaxPushStrength
	-- for a real fight, ABOVE it for easy centering.
	GlideWalkSpeed = 16,
}

-- WalkSpeed restore is deferred slightly after a glide ends so the landing
-- settles before full walking speed returns. These module-level guards keep
-- that deferred restore correct across rapid re-opens (Freefall re-entry /
-- head-bounce): the TRUE walking speed is captured only on the first
-- glide-open and held until a restore actually runs, and a generation token
-- cancels a stale restore if a newer glide started inside the delay window.
local WALK_RESTORE_DELAY = 0.3
local _trueWalkSpeed = nil   -- real walking speed, captured once per glide cycle
local _walkRestoreGen = 0    -- bumped each glide-open to invalidate old restores

-- ------------------------------------------------------------------ helpers
-- Linear approach toward a target value, frame-rate independent.
-- Same shape as GliderController's velocity smoothing -- one knob (rate)
-- pulls current toward target without overshoot. We use this in degrees,
-- converted to radians once below.
local function approach(current, target, rate, dt)
	local delta   = target - current
	local maxStep = rate * dt
	if math.abs(delta) <= maxStep then return target end
	return current + (delta > 0 and maxStep or -maxStep)
end

-- ------------------------------------------------------------------ construction
-- config (optional) lets the caller override tilt feel per-glider:
--   TiltAngle (degrees)   max tilt cap. Default 35.
--   TiltAccel (deg/s)     ramp rate toward target tilt. Default 120.
--                         Time-to-max = TiltAngle / TiltAccel seconds.
function GliderOrientation.new(character, config)
	assert(typeof(character) == "Instance", "GliderOrientation.new expects a character Instance")
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")

	local self = setmetatable({}, GliderOrientation)
	self.Character = character
	self.Humanoid  = humanoid
	self.RootPart  = rootPart

	for k, v in pairs(DEFAULTS) do self[k] = v end

	-- Optional per-glider overrides. Both values are in degrees / deg-per-sec
	-- so the user can tune them with intuitive numbers in the Attributes panel.
	if config then
		if type(config.TiltAngle) == "number" and config.TiltAngle >= 0 then
			self.TiltAngle = config.TiltAngle
		end
		if type(config.TiltAccel) == "number" and config.TiltAccel >= 0 then
			self.TiltAccel = config.TiltAccel
		end
		if type(config.GlideWalkSpeed) == "number" and config.GlideWalkSpeed >= 0 then
			self.GlideWalkSpeed = config.GlideWalkSpeed
		end
	end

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
function GliderOrientation:_buildConstraints()
	local att = Instance.new("Attachment")
	att.Name = "GliderOrientationAttachment"
	att.Parent = self.RootPart

	local ao = Instance.new("AlignOrientation")
	ao.Name = "GliderOrientationAlign"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = true  -- snap to our CFrame; we do our own smoothing
	ao.Parent = self.RootPart

	self._attachment = att
	self._align      = ao
end

function GliderOrientation:_destroyConstraints()
	if self._align      then self._align:Destroy();      self._align = nil      end
	if self._attachment then self._attachment:Destroy(); self._attachment = nil end
end

-- ------------------------------------------------------------------ lifecycle
function GliderOrientation:Start()
	if self._running then return end
	self._running = true

	self._savedAutoRotate = self.Humanoid.AutoRotate
	self.Humanoid.AutoRotate = false

	-- Drop WalkSpeed to the glide value so air-control can't overpower the wind.
	-- Capture the real walking speed only ONCE per cycle: if a deferred restore
	-- from a previous glide is still pending (re-open within the delay window),
	-- _trueWalkSpeed already holds the real speed, so we must not re-read the
	-- lowered glide value. Bumping the generation cancels that pending restore.
	_walkRestoreGen = _walkRestoreGen + 1
	if _trueWalkSpeed == nil then
		_trueWalkSpeed = self.Humanoid.WalkSpeed
	end
	self.Humanoid.WalkSpeed = self.GlideWalkSpeed

	self._currentPitch = 0
	self._currentRoll  = 0

	self:_buildConstraints()

	self._updateConn = RunService.Heartbeat:Connect(function(dt)
		self:_update(dt)
	end)
end

function GliderOrientation:Stop()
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

	-- Restore the walking WalkSpeed after a short delay, so the landing settles
	-- before full speed returns. Tagged with the current generation: if a new
	-- glide opens within the delay, _walkRestoreGen changes and this stale
	-- restore is skipped (the new glide owns the speed now).
	local humanoid = self.Humanoid
	local gen = _walkRestoreGen
	task.delay(WALK_RESTORE_DELAY, function()
		if gen ~= _walkRestoreGen then return end
		if _trueWalkSpeed ~= nil and humanoid and humanoid.Parent then
			humanoid.WalkSpeed = _trueWalkSpeed
		end
		_trueWalkSpeed = nil
	end)
end

function GliderOrientation:IsRunning() return self._running end

-- ------------------------------------------------------------------ per-frame update
function GliderOrientation:_update(dt)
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

	-- Input -> target tilt (in radians).
	--   W (forwardAmount > 0) -> pitch forward (head-down) -> negative pitch around local X
	--   D (rightAmount   > 0) -> bank right (right shoulder down) -> negative roll around local Z
	-- With no input, target collapses to zero so the body returns to upright.
	local maxRad   = math.rad(self.TiltAngle)
	local accelRad = math.rad(self.TiltAccel)
	local targetPitch = -forwardAmount * maxRad
	local targetRoll  = -rightAmount   * maxRad

	-- Linear approach in radians at TiltAccel deg/s. Same shape as the
	-- velocity smoothing in GliderController, so tilt and movement feel
	-- identical -- both ramp at a configured rate, both decay at that rate.
	self._currentPitch = approach(self._currentPitch, targetPitch, accelRad, dt)
	self._currentRoll  = approach(self._currentRoll,  targetRoll,  accelRad, dt)

	align.CFrame = baseCF * CFrame.Angles(self._currentPitch, 0, self._currentRoll)
end

-- ------------------------------------------------------------------ cleanup
function GliderOrientation:Destroy()
	self:Stop()
end

return GliderOrientation
