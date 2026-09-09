local RunService = game:GetService("RunService")

local SkydiveOrientation = {}
SkydiveOrientation.__index = SkydiveOrientation

local DEFAULTS = {
	MaxPitch       = math.rad(35),
	MaxRoll        = math.rad(40),
	TiltSmoothTime = 0.35,
}

local function smoothAngle(current, target, smoothTime, dt)
	if smoothTime <= 0 then return target end
	local alpha = 1 - math.exp(-dt / smoothTime)
	return current + (target - current) * alpha
end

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

function SkydiveOrientation:_buildConstraints()
	local att = Instance.new("Attachment")
	att.Name = "SkydiveOrientationAttachment"
	att.Parent = self.RootPart

	local ao = Instance.new("AlignOrientation")
	ao.Name = "SkydiveOrientationAlign"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = true
	ao.Parent = self.RootPart

	self._attachment = att
	self._align      = ao
end

function SkydiveOrientation:_destroyConstraints()
	if self._align      then self._align:Destroy();      self._align = nil      end
	if self._attachment then self._attachment:Destroy(); self._attachment = nil end
end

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

function SkydiveOrientation:_update(dt)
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

	local targetPitch = -forwardAmount * self.MaxPitch
	local targetRoll  = -rightAmount   * self.MaxRoll

	self._currentPitch = smoothAngle(self._currentPitch, targetPitch, self.TiltSmoothTime, dt)
	self._currentRoll  = smoothAngle(self._currentRoll,  targetRoll,  self.TiltSmoothTime, dt)

	align.CFrame = baseCF * CFrame.Angles(self._currentPitch, 0, self._currentRoll)
end

function SkydiveOrientation:Destroy()
	self:Stop()
end

return SkydiveOrientation
