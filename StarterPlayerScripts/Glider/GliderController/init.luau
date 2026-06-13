-- GliderController
-- Shared movement module for ALL glider variants.
-- start() takes a config table so each variant can have its own tuning.
--
-- Movement model: tilt-and-slide, mirroring the skydive controller.
--   * Body tilt comes from SkydiveOrientation: WASD pitch/roll the character,
--     yaw stays camera-aligned. Same module the freefall uses, so the visual
--     transition fall -> glide is seamless.
--   * Horizontal velocity is WASD-driven (Humanoid.MoveDirection * HorizontalSpeed),
--     not always-on forward thrust. With no input, horizontal momentum decays
--     to zero and the player drops straight at MaxFallSpeed.
--   * Vertical: only raise Y if falling faster than MaxFallSpeed, so the
--     OpenPopVelocity upward kick passes through and decays via gravity until
--     the clamp catches it.
--   * WindEffect adds a horizontal nudge on top, scaled by 1 - WindResistance.

local RunService = game:GetService("RunService")

local WindEffect        = require(script:WaitForChild("WindEffect"))
local GliderOrientation = require(script:WaitForChild("GliderOrientation"))

local GliderController  = {}
local connection        = nil
local activeOrientation = nil  -- GliderOrientation instance owning the body tilt

-- config fields:
--   MaxFallSpeed     (number, negative)  Y velocity clamp while gliding              (required)
--   HorizontalSpeed  (number, >= 0)      WASD-driven horizontal speed cap (studs/s)  (optional, default 30)
--   HorizontalAccel  (number, >= 0)      stud/s^2 toward target horizontal velocity  (optional, default 80)
--                                        Time to reach max = HorizontalSpeed / HorizontalAccel.
--   TiltAngle        (number, >= 0)      max tilt cap in DEGREES                     (optional, default 35)
--   TiltAccel        (number, >= 0)      degrees/sec toward target tilt              (optional, default 120)
--                                        Time to reach max = TiltAngle / TiltAccel.
--   OpenPopVelocity  (number, >= 0)      upward kick when opened mid-fall            (optional, default 100)
--   WindResistance   (number, 0..1)      how much wind pushes the glider             (optional, default 0.3)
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

-- Linear approach toward a target value, frame-rate independent.
-- Same helper SkydiveController uses for horizontal velocity smoothing.
local function approach(current, target, accel, dt)
	local delta   = target - current
	local maxStep = accel * dt
	if math.abs(delta) <= maxStep then return target end
	return current + (delta > 0 and maxStep or -maxStep)
end

function GliderController.start(character, config)
	-- Was a glide already running? If so this start() is a Freefall RE-entry
	-- (e.g. bouncing off another player's head), not a first open -- so the
	-- parachute-pop below must be skipped. Captured before stop() clears it.
	local alreadyGliding = connection ~= nil
	GliderController.stop()
	if not character then return end

	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	local cfg = defaults(config)

	-- Body tilt: WASD pitches/rolls the character. Same logic the skydive
	-- uses (this module is a sibling-owned copy of SkydiveOrientation), so
	-- the visual feel of fall -> glide is consistent. Yaw stays camera-
	-- aligned -- A/D banks the body AND strafes the velocity (handled in
	-- the Heartbeat loop below). Orientation also saves/restores
	-- Humanoid.AutoRotate so we don't have to. cfg.TiltAngle and TiltAccel
	-- let each glider tune its own tilt cap and ramp rate.
	activeOrientation = GliderOrientation.new(character, cfg)
	activeOrientation:Start()

	-- Parachute-pop: if the glider opens while the player is falling,
	-- kick Y velocity upward so they visibly rise before settling into
	-- the glide. Gravity decays this naturally until the clamp below
	-- catches it at MaxFallSpeed. Skipped if already moving upward
	-- (e.g. opened on a jump) so we don't kill existing momentum.
	-- Fire ONLY on a genuine first open. On a Freefall re-entry while already
	-- gliding (alreadyGliding), the glide is conceptually still ongoing and
	-- re-popping would relaunch the player upward -- the head-bounce bug.
	if cfg.OpenPopVelocity > 0 and not alreadyGliding then
		local v = root.AssemblyLinearVelocity
		if v.Y < 0 then
			root.AssemblyLinearVelocity = Vector3.new(v.X, cfg.OpenPopVelocity, v.Z)
		end
	end

	WindEffect.start(cfg)

	-- Track horizontal velocity internally. Reading from
	-- AssemblyLinearVelocity doesn't work because the Humanoid's internal
	-- controller resets it every frame (same bug that broke wind).
	local hVelX = 0
	local hVelZ = 0

	connection = RunService.Heartbeat:Connect(function(dt)
		if not root.Parent then
			GliderController.stop()
			return
		end

		local v = root.AssemblyLinearVelocity

		-- Vertical: only raise Y if falling too fast. Positive Y (the pop)
		-- passes through untouched and decays via gravity.
		local newY = v.Y
		if newY < cfg.MaxFallSpeed then
			newY = cfg.MaxFallSpeed
		end
		root.AssemblyLinearVelocity = Vector3.new(v.X, newY, v.Z)

		-- Horizontal: tracked internally so the Humanoid can't fight it.
		-- approach() smoothly accelerates toward HorizontalSpeed and
		-- decelerates back to 0 when keys are released.
		local moveDir = humanoid and humanoid.MoveDirection or Vector3.zero
		local targetVX = moveDir.X * cfg.HorizontalSpeed
		local targetVZ = moveDir.Z * cfg.HorizontalSpeed
		hVelX = approach(hVelX, targetVX, cfg.HorizontalAccel, dt)
		hVelZ = approach(hVelZ, targetVZ, cfg.HorizontalAccel, dt)

		-- Wind bias (studs/sec, not dt-scaled)
		local windBias = WindEffect.update(dt)

		-- Apply horizontal movement + wind as CFrame displacement.
		-- CFrame moves can't be overridden by the Humanoid.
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

	-- Stop body tilt and let the humanoid take over yaw + AutoRotate again.
	-- Orientation:Stop() snaps the root upright (yaw-only) so the humanoid
	-- doesn't inherit a weird tilted orientation when walking.
	if activeOrientation then
		activeOrientation:Stop()
		activeOrientation = nil
	end
end

return GliderController