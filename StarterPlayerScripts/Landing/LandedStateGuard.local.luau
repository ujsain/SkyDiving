local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventHub    = require(ReplicatedStorage:WaitForChild("EventHub"))
local stateRemote = EventHub.PlayerStateChanged

local player = Players.LocalPlayer

local SPAWN_X_THRESHOLD = -250

local CHECK_INTERVAL = 1

local lastCheck = 0
local fired     = false

player:GetAttributeChangedSignal("PlayerState"):Connect(function()
	if player:GetAttribute("PlayerState") == "Landed" then
		fired = false
	end
end)

RunService.Heartbeat:Connect(function()
	if fired then return end

	if player:GetAttribute("PlayerState") ~= "Landed" then return end

	local now = os.clock()
	if (now - lastCheck) < CHECK_INTERVAL then return end
	lastCheck = now

	local character = player.Character
	if not character then return end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return end

	if root.Position.X < SPAWN_X_THRESHOLD then
		fired = true
		stateRemote:FireServer("Idle")
	end
end)
