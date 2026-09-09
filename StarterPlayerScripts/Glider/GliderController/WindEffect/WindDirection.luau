local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local CARDINAL_DIRECTIONS = {
	Vector3.new( 1, 0,  0),
	Vector3.new(-1, 0,  0),
	Vector3.new( 0, 0,  1),
	Vector3.new( 0, 0, -1),
}

local MIN_SPEED = 5

local WindDirection = {}

function WindDirection.pick(): Vector3
	local char = LocalPlayer.Character
	if not char then
		return CARDINAL_DIRECTIONS[math.random(1, 4)]
	end

	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then
		return CARDINAL_DIRECTIONS[math.random(1, 4)]
	end

	local vel = root.AssemblyLinearVelocity
	local hVel = Vector3.new(vel.X, 0, vel.Z)

	if hVel.Magnitude < MIN_SPEED then
		return CARDINAL_DIRECTIONS[math.random(1, 4)]
	end

	local moveDir = hVel.Unit

	local worstDot   = math.huge
	local worstIndex = nil
	for i, dir in CARDINAL_DIRECTIONS do
		local d = moveDir:Dot(dir)
		if d < worstDot then
			worstDot   = d
			worstIndex = i
		end
	end

	local candidates = {}
	for i, dir in CARDINAL_DIRECTIONS do
		if i ~= worstIndex then
			table.insert(candidates, dir)
		end
	end

	return candidates[math.random(1, #candidates)]
end

return WindDirection
