--[[
	LandedStateGuard
	Safety net for the edge case where a player lands but skips the
	TeleportPoint and walks directly to the plane.

	RespawnAfterLanding normally fires "Idle" when the player touches
	the TeleportPoint detector. If they skip it, PlayerState stays
	"Landed" forever and PlaneSystem can never promote them to "Boarding".

	Fix: once the player's X position crosses below SPAWN_X_THRESHOLD
	while still in "Landed" state, fire "Idle" exactly once.
	A `fired` flag ensures it never spams -- it resets only when the
	player re-enters the "Landed" state (i.e. next jump).
]]

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventHub    = require(ReplicatedStorage:WaitForChild("EventHub"))
local stateRemote = EventHub.PlayerStateChanged

local player = Players.LocalPlayer

-- X position below which we consider the player to be back at the spawn/plane side.
-- Matches the layout agreed in LandedStateGuard plan (plane side = X < -150).
local SPAWN_X_THRESHOLD = -250

-- Throttle: only sample position once per second, not every frame.
local CHECK_INTERVAL = 1

local lastCheck = 0   -- time of last position sample
local fired     = false  -- true once we've sent "Idle" for this landing

-- Reset the fired flag each time the player freshly enters "Landed" state,
-- so the guard is armed again for the next jump.
player:GetAttributeChangedSignal("PlayerState"):Connect(function()
	if player:GetAttribute("PlayerState") == "Landed" then
		fired = false
	end
end)

RunService.Heartbeat:Connect(function()
	-- Already handled this landing -- nothing to do.
	if fired then return end

	-- Only relevant while stuck in "Landed".
	if player:GetAttribute("PlayerState") ~= "Landed" then return end

	-- Throttle to once per second.
	local now = os.clock()
	if (now - lastCheck) < CHECK_INTERVAL then return end
	lastCheck = now

	-- Check character + root exist.
	local character = player.Character
	if not character then return end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return end

	-- Fire "Idle" exactly once when the player crosses into spawn territory.
	if root.Position.X < SPAWN_X_THRESHOLD then
		fired = true
		stateRemote:FireServer("Idle")
	end
end)
