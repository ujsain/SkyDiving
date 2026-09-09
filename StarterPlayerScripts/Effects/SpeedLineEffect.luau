local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local SpeedLineEffect = {}

local StartRate = 10
local MaxRate = 1500
local StepAmount = 10
local StepInterval = 0.3
local Offset = 10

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
