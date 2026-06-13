------------------------------------------------------
-- BladeSpinClient (LocalScript)
-- Spins every Copter's blades LOCALLY on this client -- our
-- own copter AND every other player's -- by animating
-- BladeMotor.C0 on RenderStepped. Nothing replicates: the
-- server builds the Motor6D (Copter.BladeSpin) and never
-- touches C0, so the spin is perfectly smooth regardless of
-- network quality.
--
-- Lives in StarterPlayerScripts (NOT inside the tool) so it
-- outlives every tool clone. A script parented in the tool
-- dies with the clone and strands its loop -- same reason
-- GliderClient owns the glide animation from out here.
------------------------------------------------------
local CollectionService = game:GetService("CollectionService")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GLIDER_TAG     = "Glider"
local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")
local SPIN_SPEED     = 1200  -- degrees/sec (~3.33 rotations/sec)

-- copter tool -> RenderStepped connection (or `true` while binding)
local spinning = {}

local function unbind(tool)
	local conn = spinning[tool]
	if typeof(conn) == "RBXScriptConnection" then
		conn:Disconnect()
	end
	spinning[tool] = nil
end

local function bind(tool)
	if spinning[tool] then return end
	-- Skip the templates in ReplicatedStorage; only animate live clones.
	if tool:IsDescendantOf(GLIDERS_FOLDER) then return end
	if not tool:IsA("Tool") then return end

	-- Only the Copter has blades -- everything else tagged "Glider" is static.
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:FindFirstChild("CopterBlades")) then return end

	-- NOTE: unlike GliderClient we do NOT skip other players' gliders -- we
	-- WANT to render their blade spin on our screen.

	-- Reserve the slot now so a second tag event can't double-bind while we
	-- wait for the motor to replicate in.
	spinning[tool] = true

	task.spawn(function()
		-- The server builds BladeMotor on the live clone; it may not have
		-- replicated yet. Wait, with a bail-out if the tool dies meanwhile.
		local motor = handle:WaitForChild("BladeMotor", 10)
		if not motor or spinning[tool] ~= true then
			if spinning[tool] == true then spinning[tool] = nil end
			return
		end

		local baseC0 = motor.C0

		spinning[tool] = RunService.RenderStepped:Connect(function()
			if not motor.Parent then return end
			-- Phase-locked off the synced server clock so every client agrees
			-- on the angle without sending anything. % 360 keeps it bounded
			-- over long sessions.
			local deg = (SPIN_SPEED * workspace:GetServerTimeNow()) % 360
			motor.C0 = baseC0 * CFrame.Angles(0, math.rad(deg), 0)
		end)
	end)
end

-- Bind what's already here + anything tagged later: our own clones from
-- ToolEquip, and other players' copters replicating in when they equip.
for _, tool in ipairs(CollectionService:GetTagged(GLIDER_TAG)) do
	bind(tool)
end
CollectionService:GetInstanceAddedSignal(GLIDER_TAG):Connect(bind)
-- Fires on tag removal AND on Destroy(), so this covers unequip-destroy cleanup.
CollectionService:GetInstanceRemovedSignal(GLIDER_TAG):Connect(unbind)
