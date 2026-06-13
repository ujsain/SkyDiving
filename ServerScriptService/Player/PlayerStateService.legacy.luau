--[[
	PlayerStateService
	Maintains a replicated "PlayerState" attribute on every Player.

	Possible values:
	  "Idle"       – on the ground, not doing anything
	  "Boarding"   – near a plane, countdown running
	  "Cutscene"   – inside the plane cutscene
	  "Skydiving"  – free-falling after the plane threw them
	  "Gliding"    – parachute / glider is open
	  "Landed"     – just touched down on the podium

	Server-driven transitions (Boarding, Cutscene) are set directly
	by PlaneSystem / CutsceneRunner via SetAttribute.

	Client-driven transitions (Skydiving, Gliding, Landed) are
	requested through the PlayerStateChanged RemoteEvent and
	validated here.

	Querying from any script:
	  player:GetAttribute("PlayerState")  --> string
]]

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventHub    = require(ReplicatedStorage:WaitForChild("EventHub"))
local stateRemote = EventHub.PlayerStateChanged

---------------------------------------------------------------------------
-- Allowed client-requested states (server-driven states are set directly)
---------------------------------------------------------------------------
local CLIENT_STATES = {
	Skydiving = true,
	Gliding   = true,
	Landed    = true,
	Idle      = true,
}

---------------------------------------------------------------------------
-- Initialise + reset on respawn
---------------------------------------------------------------------------
Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("PlayerState", "Idle")

	player.CharacterAdded:Connect(function()
		player:SetAttribute("PlayerState", "Idle")
	end)
end)

-- Handle players already in the server (studio play-solo, late require)
for _, player in ipairs(Players:GetPlayers()) do
	if not player:GetAttribute("PlayerState") then
		player:SetAttribute("PlayerState", "Idle")
	end
end

---------------------------------------------------------------------------
-- Client requests
---------------------------------------------------------------------------
stateRemote.OnServerEvent:Connect(function(player, newState)
	if type(newState) ~= "string" then return end
	if not CLIENT_STATES[newState] then return end
	player:SetAttribute("PlayerState", newState)
end)
