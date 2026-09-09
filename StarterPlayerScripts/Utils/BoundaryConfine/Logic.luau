--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type Config = {
	MIN_X: number,
	MAX_X: number,
	MIN_Z: number,
	MAX_Z: number,
	PUSHBACK_SPEED: number,
	PUSHBACK_GAIN: number,
	DEADZONE: number,
	HARD_TELEPORT_BUFFER: number,
}

local Logic = {}

local DEFAULTS: Config = {
	MIN_X = -1000,
	MAX_X = 1000,
	MIN_Z = -1000,
	MAX_Z = 1000,
	PUSHBACK_SPEED = 80,
	PUSHBACK_GAIN = 8,
	DEADZONE = 2,
	HARD_TELEPORT_BUFFER = 150,
}

local player = Players.LocalPlayer

local active = false
local hasLeftGround = false
local activeConfig: Config = DEFAULTS
local hrp: BasePart? = nil
local humanoid: Humanoid? = nil
local heartbeatConn: RBXScriptConnection? = nil
local charAddedConn: RBXScriptConnection? = nil
local charRemovingConn: RBXScriptConnection? = nil

local function bindCharacter(char: Model)
	hrp = char:WaitForChild("HumanoidRootPart", 5) :: BasePart
	humanoid = char:WaitForChild("Humanoid", 5) :: Humanoid
	hasLeftGround = false
end

local function unbindCharacter()
	hrp = nil
	humanoid = nil
end

local function axisVel(out: number, vCur: number, cfg: Config): number
	if math.abs(out) <= cfg.DEADZONE then
		if (out > 0 and vCur < 0) or (out < 0 and vCur > 0) then
			return 0
		end
		return vCur
	end
	local sign = out > 0 and 1 or -1
	local speed = math.min(math.abs(out) * cfg.PUSHBACK_GAIN, cfg.PUSHBACK_SPEED)
	return sign * speed
end

local function step()
	local root = hrp
	if not root or not root.Parent then
		return
	end

	local hum = humanoid
	if hum and hum.Parent then
		local airborne = hum.FloorMaterial == Enum.Material.Air
		if not hasLeftGround then
			if airborne then
				hasLeftGround = true
			end
		elseif not airborne then
			Logic.stop()
			return
		end
	end

	local cfg = activeConfig
	local pos = root.Position
	local x, z = pos.X, pos.Z
	local clampedX = math.clamp(x, cfg.MIN_X, cfg.MAX_X)
	local clampedZ = math.clamp(z, cfg.MIN_Z, cfg.MAX_Z)

	local outX = clampedX - x
	local outZ = clampedZ - z

	if outX == 0 and outZ == 0 then
		return
	end

	if math.abs(outX) > cfg.HARD_TELEPORT_BUFFER or math.abs(outZ) > cfg.HARD_TELEPORT_BUFFER then
		root.CFrame = root.CFrame + Vector3.new(outX, 0, outZ)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
		return
	end

	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(
		axisVel(outX, v.X, cfg),
		v.Y,
		axisVel(outZ, v.Z, cfg)
	)
end

function Logic.start(config: {[string]: any}?)
	if active then
		return
	end
	active = true
	hasLeftGround = false

	local merged: Config = table.clone(DEFAULTS)
	if config then
		for k, v in pairs(config) do
			merged[k] = v
		end
	end
	activeConfig = merged

	if player.Character then
		bindCharacter(player.Character)
	end
	charAddedConn = player.CharacterAdded:Connect(bindCharacter)
	charRemovingConn = player.CharacterRemoving:Connect(unbindCharacter)
	heartbeatConn = RunService.Heartbeat:Connect(step)
end

function Logic.stop()
	if not active then
		return
	end
	active = false
	hasLeftGround = false

	if heartbeatConn then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
	if charAddedConn then
		charAddedConn:Disconnect()
		charAddedConn = nil
	end
	if charRemovingConn then
		charRemovingConn:Disconnect()
		charRemovingConn = nil
	end
	hrp = nil
	humanoid = nil
end

function Logic.isActive(): boolean
	return active
end

return Logic
