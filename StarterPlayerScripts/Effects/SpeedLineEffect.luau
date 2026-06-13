-- SpeedLineEffect (ModuleScript in ReplicatedStorage)
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local SpeedLineEffect = {}

-- Configurable values
local StartRate = 10       -- rate when dive starts
local MaxRate = 1500        -- rate cap
local StepAmount = 10       -- how much to add each step
local StepInterval = 0.3    -- seconds between each bump
local Offset = 10

-- Internal state
local connection = nil
local currentRate = StartRate
local lastStepTime = 0
local Speedlines = script:WaitForChild("Speedlines")

function SpeedLineEffect.Start()
	if connection then
		warn("SpeedLineEffect already running.")
		return
	end

	local Camera = workspace.CurrentCamera
	local player = Players.LocalPlayer

	Speedlines.Parent = Camera
	currentRate = StartRate
	lastStepTime = tick()

	connection = RunService.RenderStepped:Connect(function()
		local ViewportSize = Camera.ViewportSize
		local AspectRatio = ViewportSize.X / ViewportSize.Y
		Offset = (AspectRatio > 1.5) and 10 or 13

		Speedlines.CFrame = Camera.CFrame + Camera.CFrame.LookVector * (Offset / (Camera.FieldOfView / 70))

		-- Step up every StepInterval seconds
		if tick() - lastStepTime >= StepInterval and currentRate < MaxRate then
			currentRate = math.min(currentRate + StepAmount, MaxRate)
			lastStepTime = tick()
		end

		Speedlines.Attachment.ParticleEmitter.Rate = currentRate
	end)
end

function SpeedLineEffect.Stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end

	if Speedlines and Speedlines:FindFirstChild("Attachment") then
		local emitter = Speedlines.Attachment:FindFirstChildOfClass("ParticleEmitter")
		if emitter then
			emitter.Rate = 0
		end
	end

	if Speedlines then
		Speedlines.Parent = script
	end
end

return SpeedLineEffect