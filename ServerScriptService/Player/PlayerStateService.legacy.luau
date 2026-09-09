local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventHub    = require(ReplicatedStorage:WaitForChild("EventHub"))
local stateRemote = EventHub.PlayerStateChanged

local CLIENT_STATES = {
	Skydiving = true,
	Gliding   = true,
	Landed    = true,
	Idle      = true,
}

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("PlayerState", "Idle")

	player.CharacterAdded:Connect(function()
		player:SetAttribute("PlayerState", "Idle")
	end)
end)

for _, player in ipairs(Players:GetPlayers()) do
	if not player:GetAttribute("PlayerState") then
		player:SetAttribute("PlayerState", "Idle")
	end
end

stateRemote.OnServerEvent:Connect(function(player, newState)
	if type(newState) ~= "string" then return end
	if not CLIENT_STATES[newState] then return end
	player:SetAttribute("PlayerState", newState)
end)
