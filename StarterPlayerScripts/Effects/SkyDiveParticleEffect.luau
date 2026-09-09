local SkyDiveParticleEffect = {}
local Players = game:GetService("Players")

local localPlayer = Players.LocalPlayer

local TEMPLATE_PART    = script:WaitForChild("SmokePart")
local TEMPLATE_EMITTER = TEMPLATE_PART:WaitForChild("Smoke")

local VELOCITY_INHERITANCE = 1
local EMIT_RATE            = 150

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

local activeTrails = {}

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

	emitter.VelocityInheritance = VELOCITY_INHERITANCE
	emitter.Rate                = EMIT_RATE

	emitter.Enabled = true
	emitter.Parent  = attachment

	return attachment, emitter
end

function SkyDiveParticleEffect.StartEffect()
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

function SkyDiveParticleEffect.StopEffect()
	if #activeTrails == 0 then return end

	local trailsToCleanup = activeTrails
	activeTrails = {}

	for _, trail in ipairs(trailsToCleanup) do
		if trail.emitter and trail.emitter.Parent then
			trail.emitter.Enabled = false
		end
	end

	task.delay(2.1, function()
		for _, trail in ipairs(trailsToCleanup) do
			if trail.attachment and trail.attachment.Parent then
				trail.attachment:Destroy()
			end
		end
	end)
end

return SkyDiveParticleEffect
