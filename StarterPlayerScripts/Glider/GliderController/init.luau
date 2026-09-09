local RunService = game:GetService("RunService")

local WindEffect        = require(script:WaitForChild("WindEffect"))
local GliderOrientation = require(script:WaitForChild("GliderOrientation"))

local GliderController  = {}
local connection        = nil
local activeOrientation = nil

local function defaults(config)
	return {
		MaxFallSpeed    = (config and config.MaxFallSpeed)    or -40,
		HorizontalSpeed = (config and config.HorizontalSpeed) or 30,
		HorizontalAccel = (config and config.HorizontalAccel) or 80,
		TiltAngle       = (config and config.TiltAngle)       or 35,
		TiltAccel       = (config and config.TiltAccel)       or 120,
		OpenPopVelocity = (config and config.OpenPopVelocity) or 100,
		WindResistance  = (config and config.WindResistance)  or 0.3,
	}
end

local function approach(current, target, accel, dt)
	local delta   = target - current
	local maxStep = accel * dt
	if math.abs(delta) <= maxStep then return target end
	return current + (delta > 0 and maxStep or -maxStep)
end

function GliderController.start(character, config)
	local alreadyGliding = connection ~= nil
	GliderController.stop()
	if not character then return end

	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	local cfg = defaults(config)

	activeOrientation = GliderOrientation.new(character, cfg)
	activeOrientation:Start()

	if cfg.OpenPopVelocity > 0 and not alreadyGliding then
		local v = root.AssemblyLinearVelocity
		if v.Y < 0 then
			root.AssemblyLinearVelocity = Vector3.new(v.X, cfg.OpenPopVelocity, v.Z)
		end
	end

	WindEffect.start(cfg)

	local hVelX = 0
	local hVelZ = 0

	connection = RunService.Heartbeat:Connect(function(dt)
		if not root.Parent then
			GliderController.stop()
			return
		end

		local v = root.AssemblyLinearVelocity

		local newY = v.Y
		if newY < cfg.MaxFallSpeed then
			newY = cfg.MaxFallSpeed
		end
		root.AssemblyLinearVelocity = Vector3.new(v.X, newY, v.Z)

		local moveDir = humanoid and humanoid.MoveDirection or Vector3.zero
		local targetVX = moveDir.X * cfg.HorizontalSpeed
		local targetVZ = moveDir.Z * cfg.HorizontalSpeed
		hVelX = approach(hVelX, targetVX, cfg.HorizontalAccel, dt)
		hVelZ = approach(hVelZ, targetVZ, cfg.HorizontalAccel, dt)

		local windBias = WindEffect.update(dt)

		root.CFrame = root.CFrame + Vector3.new(
			(hVelX + windBias.X) * dt,
			0,
			(hVelZ + windBias.Z) * dt
		)
	end)
end

function GliderController.stop()
	WindEffect.stop()

	if connection then
		connection:Disconnect()
		connection = nil
	end

	if activeOrientation then
		activeOrientation:Stop()
		activeOrientation = nil
	end
end

return GliderController
