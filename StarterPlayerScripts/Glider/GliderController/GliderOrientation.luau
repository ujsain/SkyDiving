local RunService = game:GetService("RunService")

local GliderOrientation = {}
GliderOrientation.__index = GliderOrientation

local DEFAULTS = {
	TiltAngle = 35,
	TiltAccel = 120,

	GlideWalkSpeed = 16,
}

local WALK_RESTORE_DELAY = 0.3
local _trueWalkSpeed = nil
local _walkRestoreGen = 0

local function approach(current, target, rate, dt)
	local delta   = target - current
	local maxStep = rate * dt
	if math.abs(delta) <= maxStep then return target end
	return current + (delta > 0 and maxStep or -maxStep)
end

function GliderOrientation.new(character, config)
	assert(typeof(character) == "Instance", "GliderOrientation.new expects a character Instance")
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")

	local self = setmetatable({}, GliderOrientation)
	self.Character = character
	self.Humanoid  = humanoid
	self.RootPart  = rootPart

	for k, v in pairs(DEFAULTS) do self[k] = v end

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

function GliderOrientation:_buildConstraints()
	local att = Instance.new("Attachment")
	att.Name = "GliderOrientationAttachment"
	att.Parent = self.RootPart

	local ao = Instance.new("AlignOrientation")
	ao.Name = "GliderOrientationAlign"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = true
	ao.Parent = self.RootPart

	self._attachment = att
	self._align      = ao
end

function GliderOrientation:_destroyConstraints()
	if self._align      then self._align:Destroy();      self._align = nil      end
	if self._attachment then self._attachment:Destroy(); self._attachment = nil end
end

function GliderOrientation:Start()
	if self._running then return end
	self._running = true

	self._savedAutoRotate = self.Humanoid.AutoRotate
	self.Humanoid.AutoRotate = false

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

function GliderOrientation:_update(dt)
	local rp = self.RootPart
	if not rp or not rp.Parent then return end
	local align = self._align
	if not align then return end

	local camera = workspace.CurrentCamera
	local flat
	if camera then
		local camLook = camera.CFrame.LookVector
		flat = Vector3.new(camLook.X, 0, camLook.Z)
	end
	if not flat or flat.Magnitude < 1e-4 then
		local rLook = rp.CFrame.LookVector
		flat = Vector3.new(rLook.X, 0, rLook.Z)
		if flat.Magnitude < 1e-4 then return end
	end
	flat = flat.Unit

	local baseCF = CFrame.lookAt(rp.Position, rp.Position + flat)

	local moveDir = self.Humanoid.MoveDirection
	local forwardAmount = moveDir:Dot(baseCF.LookVector)
	local rightAmount   = moveDir:Dot(baseCF.RightVector)

	local maxRad   = math.rad(self.TiltAngle)
	local accelRad = math.rad(self.TiltAccel)
	local targetPitch = -forwardAmount * maxRad
	local targetRoll  = -rightAmount   * maxRad

	self._currentPitch = approach(self._currentPitch, targetPitch, accelRad, dt)
	self._currentRoll  = approach(self._currentRoll,  targetRoll,  accelRad, dt)

	align.CFrame = baseCF * CFrame.Angles(self._currentPitch, 0, self._currentRoll)
end

function GliderOrientation:Destroy()
	self:Stop()
end

return GliderOrientation
