-- SkyDiveParticleEffect.lua
-- ModuleScript -- place inside ReplicatedStorage.Effects
-- Spawns smoke-trail particles from the player's hands and feet during a skydive.
--
-- Design notes:
-- The module ships with a SmokePart that contains a tuned ParticleEmitter
-- ("Smoke"). We clone that emitter onto runtime attachments instead of
-- recreating all the NumberSequence / ColorSequence keypoints in code, so
-- the look can be tuned in Studio without touching this script.
--
-- Public API mirrors SkyDiveCameraShake:
--   SkyDiveParticleEffect.StartEffect()
--   SkyDiveParticleEffect.StopEffect()

local SkyDiveParticleEffect = {}
local Players = game:GetService("Players")

local localPlayer = Players.LocalPlayer

-- =========================================================
-- TEMPLATE
-- =========================================================
local TEMPLATE_PART    = script:WaitForChild("SmokePart")
local TEMPLATE_EMITTER = TEMPLATE_PART:WaitForChild("Smoke")

-- =========================================================
-- TUNABLE SETTINGS (runtime overrides on the cloned emitter)
-- =========================================================
-- The template ParticleEmitter is tuned for a *static* SmokePart sitting
-- in the workshop. When attached to a character falling at terminal
-- velocity (~150 studs/sec), each particle gets left behind so fast that
-- it never reaches its peak size before it's far above the camera --
-- you only see tiny puffs.
--
-- Two overrides fix that:
--
-- VELOCITY_INHERITANCE = 1
--   Particles spawn moving WITH the limb (i.e. falling with the player).
--   The emitter's own (0, 8, 0) Acceleration then peels them off upward
--   relative to the character, producing a real trail going up.
--
-- RATE
--   Bumped up so the four trails read as a continuous stream rather than
--   a string of dots.
local VELOCITY_INHERITANCE = 1
local EMIT_RATE            = 150

-- =========================================================
-- LIMB MAP (supports both R15 and R6)
-- =========================================================
-- R15: Hand and Foot parts already sit at the extremities, so a zero offset
--      attachment is in the right place.
-- R6:  "Left Arm" / "Right Arm" / "Left Leg" / "Right Leg" are 1x2x1 parts
--      whose centre is at the *middle* of the limb. Push the attachment
--      to -1 on Y to land at the hand / foot end of the part.
local R15_LIMBS = {
	{ name = "LeftHand",  offset = Vector3.new(0, 0, 0) },
	{ name = "RightHand", offset = Vector3.new(0, 0, 0) },
	{ name = "LeftFoot",  offset = Vector3.new(0, 0, 0) },
	{ name = "RightFoot", offset = Vector3.new(0, 0, 0) },
}
local R6_LIMBS = {
	{ name = "Left Arm",  offset = Vector3.new(0, -1, 0) },
	{ name = "Right Arm", offset = Vector3.new(0, -1, 0) },
	{ name = "Left Leg",  offset = Vector3.new(0, -1, 0) },
	{ name = "Right Leg", offset = Vector3.new(0, -1, 0) },
}

-- =========================================================
-- INTERNAL STATE
-- =========================================================
-- Each entry: { attachment = Attachment, emitter = ParticleEmitter }
local activeTrails = {}

-- =========================================================
-- HELPERS
-- =========================================================
local function getLimbsForRig(humanoid)
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		return R15_LIMBS
	end
	return R6_LIMBS
end

local function spawnTrailOn(limbPart, offset)
	local attachment = Instance.new("Attachment")
	attachment.Name     = "SkyDiveTrail"
	attachment.Position = offset
	attachment.Parent   = limbPart

	local emitter = TEMPLATE_EMITTER:Clone()

	-- Runtime overrides for high-velocity freefall (see TUNABLE SETTINGS)
	emitter.VelocityInheritance = VELOCITY_INHERITANCE
	emitter.Rate                = EMIT_RATE

	emitter.Enabled = true
	emitter.Parent  = attachment

	return attachment, emitter
end

-- =========================================================
-- PUBLIC: START EFFECT
-- Call this when the player begins skydiving.
-- =========================================================
function SkyDiveParticleEffect.StartEffect()
	-- Cancel anything that was already running
	SkyDiveParticleEffect.StopEffect()

	local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
	local humanoid  = character:WaitForChild("Humanoid")

	local limbs = getLimbsForRig(humanoid)
	for _, info in ipairs(limbs) do
		local limbPart = character:FindFirstChild(info.name)
		if limbPart and limbPart:IsA("BasePart") then
			local attachment, emitter = spawnTrailOn(limbPart, info.offset)
			table.insert(activeTrails, { attachment = attachment, emitter = emitter })
		else
			warn("[SkyDiveParticleEffect] Missing limb part:", info.name)
		end
	end

	print("[SkyDiveParticleEffect] StartEffect spawned", #activeTrails, "trails (rig:", humanoid.RigType.Name, ")")
end

-- =========================================================
-- PUBLIC: STOP EFFECT
-- Call this when the player lands / opens parachute / dies.
-- Disables emission so already-emitted particles fade out gracefully,
-- then destroys the attachments after the max particle lifetime has passed.
-- =========================================================
function SkyDiveParticleEffect.StopEffect()
	if #activeTrails == 0 then return end

	-- Snapshot and clear so a new StartEffect mid-cleanup is safe.
	local trailsToCleanup = activeTrails
	activeTrails = {}

	-- Stop emitting NEW particles immediately, but keep the attachment
	-- alive so already-emitted particles can finish their lifetime.
	for _, trail in ipairs(trailsToCleanup) do
		if trail.emitter and trail.emitter.Parent then
			trail.emitter.Enabled = false
		end
	end

	-- Template emitter has Lifetime = 1.2..2 seconds. Wait the longest
	-- value (plus a tiny safety margin) before tearing down attachments.
	task.delay(2.1, function()
		for _, trail in ipairs(trailsToCleanup) do
			if trail.attachment and trail.attachment.Parent then
				trail.attachment:Destroy()
			end
		end
	end)
end

return SkyDiveParticleEffect
