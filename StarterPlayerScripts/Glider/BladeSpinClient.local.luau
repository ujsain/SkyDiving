local CollectionService = game:GetService("CollectionService")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GLIDER_TAG     = "Glider"
local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")
local SPIN_SPEED     = 1200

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
	if tool:IsDescendantOf(GLIDERS_FOLDER) then return end
	if not tool:IsA("Tool") then return end

	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:FindFirstChild("CopterBlades")) then return end

	spinning[tool] = true

	task.spawn(function()
		local motor = handle:WaitForChild("BladeMotor", 10)
		if not motor or spinning[tool] ~= true then
			if spinning[tool] == true then spinning[tool] = nil end
			return
		end

		local baseC0 = motor.C0

		spinning[tool] = RunService.RenderStepped:Connect(function()
			if not motor.Parent then return end
			local deg = (SPIN_SPEED * workspace:GetServerTimeNow()) % 360
			motor.C0 = baseC0 * CFrame.Angles(0, math.rad(deg), 0)
		end)
	end)
end

for _, tool in ipairs(CollectionService:GetTagged(GLIDER_TAG)) do
	bind(tool)
end
CollectionService:GetInstanceAddedSignal(GLIDER_TAG):Connect(bind)
CollectionService:GetInstanceRemovedSignal(GLIDER_TAG):Connect(unbind)
