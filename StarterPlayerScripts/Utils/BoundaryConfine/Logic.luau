--!strict
-- BoundaryConfine.Logic
-- Core boundary-confinement logic. The parent LocalScript supplies the config
-- via Logic.start(config) and toggles the system on/off based on game events.
--
-- Includes a ground-detection safety net: once the player has been confirmed
-- airborne, the next time they touch ground the module self-stops -- so even
-- if the playerLanded event misfires, we won't keep confining a grounded player.
--
-- Calling start() twice in a row is a no-op. Same for stop().

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type Config = {
	MIN_X: number,
	MAX_X: number,
	MIN_Z: number,
	MAX_Z: number,
	PUSHBACK_SPEED: number,      -- max inward speed (studs/s)
	PUSHBACK_GAIN: number,       -- stiffness: inward speed per stud outside (1/s)
	DEADZONE: number,            -- studs of tolerance at the line before we pull
	HARD_TELEPORT_BUFFER: number,
}

local Logic = {}

-- Fallback values used if the caller doesn't override a given key.
-- The parent BoundaryConfine LocalScript should be the source of truth -- these
-- exist purely so the module is still usable if start() is called with no args.
local DEFAULTS: Config = {
	MIN_X = -1000,
	MAX_X = 1000,
	MIN_Z = -1000,
	MAX_Z = 1000,
	PUSHBACK_SPEED = 80,
	PUSHBACK_GAIN = 8,   -- reaches PUSHBACK_SPEED at ~10 studs outside
	DEADZONE = 2,        -- ignore sub-2-stud overshoot to kill edge buzz
	HARD_TELEPORT_BUFFER = 150,
}

local player = Players.LocalPlayer

-- Internal state.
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
	-- New character (e.g. respawn) -- reset the ground-tracking flag.
	hasLeftGround = false
end

local function unbindCharacter()
	hrp = nil
	humanoid = nil
end

-- Per-axis inward velocity correction.
-- Returns the velocity component this axis SHOULD have to ease the player back
-- inside without overshooting. `out` is the signed inward correction
-- (clamped - pos); it is 0 when the player is inside on this axis.
local function axisVel(out: number, vCur: number, cfg: Config): number
	if math.abs(out) <= cfg.DEADZONE then
		-- Within tolerance: don't inject any inward speed (that's what caused the
		-- shoot-inside-then-drift-out buzz). Just cancel any remaining OUTWARD
		-- drift so they don't keep creeping further out.
		if (out > 0 and vCur < 0) or (out < 0 and vCur > 0) then
			return 0
		end
		return vCur
	end
	-- Proportional inward speed: scales with how far out they are, tapers toward
	-- 0 as they approach the line, capped at PUSHBACK_SPEED. The taper is what
	-- lets them settle at the edge instead of oscillating across it.
	local sign = out > 0 and 1 or -1
	local speed = math.min(math.abs(out) * cfg.PUSHBACK_GAIN, cfg.PUSHBACK_SPEED)
	return sign * speed
end

local function step()
	local root = hrp
	if not root or not root.Parent then
		return
	end

	-- ===== Ground-detection safety net =====
	-- Wait until we've actually seen the player become airborne, then watch for
	-- them touching ground again. If the playerLanded event ever fails to fire,
	-- this self-stops the loop so it isn't running while the player walks around.
	local hum = humanoid
	if hum and hum.Parent then
		local airborne = hum.FloorMaterial == Enum.Material.Air
		if not hasLeftGround then
			if airborne then
				hasLeftGround = true
			end
		elseif not airborne then
			-- They were airborne and are now on something. Stop ourselves.
			Logic.stop()
			return
		end
	end

	-- ===== Boundary enforcement =====
	local cfg = activeConfig
	local pos = root.Position
	local x, z = pos.X, pos.Z
	local clampedX = math.clamp(x, cfg.MIN_X, cfg.MAX_X)
	local clampedZ = math.clamp(z, cfg.MIN_Z, cfg.MAX_Z)

	-- Signed inward correction per axis (0 when inside on that axis).
	local outX = clampedX - x
	local outZ = clampedZ - z

	-- Inside the box -- nothing to do.
	if outX == 0 and outZ == 0 then
		return
	end

	-- Way outside: hard-teleport to the nearest edge, preserving Y and rotation.
	if math.abs(outX) > cfg.HARD_TELEPORT_BUFFER or math.abs(outZ) > cfg.HARD_TELEPORT_BUFFER then
		root.CFrame = root.CFrame + Vector3.new(outX, 0, outZ)
		-- Kill outward horizontal momentum so they don't sail right back out.
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
		return
	end

	-- Slightly outside: ease inward with a deadzoned, PROPORTIONAL pull instead
	-- of slamming velocity to a fixed inward speed every frame. The old approach
	-- shot the player back inside, let them drift out, then slammed them again --
	-- a per-frame in/out buzz that the pet follower mirrored as a shake.
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(
		axisVel(outX, v.X, cfg),
		v.Y,
		axisVel(outZ, v.Z, cfg)
	)
end

-- Begin confining the player.
-- `config` is optional; any keys it provides override the module defaults.
-- Safe to call multiple times -- subsequent calls while active are no-ops.
function Logic.start(config: {[string]: any}?)
	if active then
		return
	end
	active = true
	hasLeftGround = false

	-- Build the effective config: defaults overlaid with caller-supplied values.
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

-- Stop confining the player. Safe to call multiple times.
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

-- For convenience / debugging.
function Logic.isActive(): boolean
	return active
end

return Logic
