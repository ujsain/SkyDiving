local RunService = game:GetService("RunService")

local SkydiveOrientation = require(script:WaitForChild("SkydiveOrientation"))

local SkydiveController = {}
SkydiveController.__index = SkydiveController
SkydiveController._active = nil

local EventHub = require(game.ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedFalling = EventHub.playerStartedFalling
local playerLanded = EventHub.playerLanded

local DEFAULTS = {
	FallAnimId       = "rbxassetid://72336034066699",
	TriggerVelocity  = -80,
	TerminalVelocity = -150,
	FallAcceleration = 10,
	HorizontalSpeed  = 250,
	HorizontalAccel  = 180,
}

local function approach(current, target, accel, dt)
	local delta   = target - current
	local maxStep = accel * dt
	if math.abs(delta) <= maxStep then return target end
	return current + (delta > 0 and maxStep or -maxStep)
end

function SkydiveController.getActive()
	return SkydiveController._active
end

function SkydiveController.new(character)
	assert(typeof(character) == "Instance", "SkydiveController.new expects a character Instance")
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")
	local animator = humanoid:WaitForChild("Animator")

	local self = setmetatable({}, SkydiveController)
	self.Character = character
	self.Humanoid  = humanoid
	self.RootPart  = rootPart
	self.Animator  = animator

	for k, v in pairs(DEFAULTS) do self[k] = v end

	self._orientation = SkydiveOrientation.new(character)

	self._isFalling  = false
	self._suspended  = false
	self._fallTrack  = nil
	self._updateConn = nil
	self._autoConn   = nil
	self._diedConn   = nil

	self:_loadAnimation()

	self._diedConn = humanoid.Died:Connect(function()
		self:Destroy()
	end)

	SkydiveController._active = self
	return self
end

function SkydiveController:_loadAnimation()
	local anim = Instance.new("Animation")
	anim.AnimationId = self.FallAnimId
	local track = self.Animator:LoadAnimation(anim)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped   = true
	self._fallTrack = track
end

function SkydiveController:StartAnimation()
	if self._fallTrack and not self._fallTrack.IsPlaying then
		self._fallTrack:Play()
	end
end

function SkydiveController:StopAnimation()
	if self._fallTrack and self._fallTrack.IsPlaying then
		self._fallTrack:Stop()
	end
end

function SkydiveController:_applyVelocity(dt)
	local rp = self.RootPart
	if not rp or not rp.Parent then return end

	local v = rp.AssemblyLinearVelocity

	local newY = v.Y - self.FallAcceleration * dt
	if newY < self.TerminalVelocity then newY = self.TerminalVelocity end

	local moveDir  = self.Humanoid.MoveDirection
	local targetVX = moveDir.X * self.HorizontalSpeed
	local targetVZ = moveDir.Z * self.HorizontalSpeed
	local newX = approach(v.X, targetVX, self.HorizontalAccel, dt)
	local newZ = approach(v.Z, targetVZ, self.HorizontalAccel, dt)

	rp.AssemblyLinearVelocity = Vector3.new(newX, newY, newZ)
end

function SkydiveController:StartFall()
	if self._isFalling or self._suspended then return end
	self._isFalling = true

	self:StartAnimation()
	self._orientation:Start()
	playerStartedFalling:Fire()

	self._updateConn = RunService.Heartbeat:Connect(function(dt)
		if self.Humanoid.Health <= 0 then
			self:StopFall()
			return
		end
		self:_applyVelocity(dt)
	end)
end

function SkydiveController:StopFall()
	if not self._isFalling then return end
	self._isFalling = false

	self:StopAnimation()
	self._orientation:Stop()

	if self._updateConn then
		self._updateConn:Disconnect()
		self._updateConn = nil
	end
end

function SkydiveController:IsFalling()   return self._isFalling  end
function SkydiveController:IsSuspended() return self._suspended end

function SkydiveController:Suspend()
	if self._suspended then return end
	self._suspended = true
	self:StopFall()
end

function SkydiveController:Resume()
	if not self._suspended then return end
	self._suspended = false
end

function SkydiveController:EnableAutoTrigger()
	if self._autoConn then return end
	self._autoConn = RunService.Heartbeat:Connect(function()
		if self._suspended then return end

		local rp = self.RootPart
		if not rp or not rp.Parent then return end
		if self.Humanoid.Health <= 0 then return end

		local isInAir = self.Humanoid.FloorMaterial == Enum.Material.Air
		local vy = rp.AssemblyLinearVelocity.Y

		if not self._isFalling then
			if isInAir and vy < self.TriggerVelocity then
				self:StartFall()
			end
		else
			if not isInAir then
				self:StopFall()
				playerLanded:Fire()
			end
		end
	end)
end

function SkydiveController:DisableAutoTrigger()
	if self._autoConn then
		self._autoConn:Disconnect()
		self._autoConn = nil
	end
end

function SkydiveController:Destroy()
	self:DisableAutoTrigger()
	self:StopFall()
	if self._orientation then
		self._orientation:Destroy()
		self._orientation = nil
	end
	if self._fallTrack then
		self._fallTrack:Destroy()
		self._fallTrack = nil
	end
	if self._diedConn then
		self._diedConn:Disconnect()
		self._diedConn = nil
	end
	if SkydiveController._active == self then
		SkydiveController._active = nil
	end
end

return SkydiveController
