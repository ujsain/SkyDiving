--[[
	ToolEquipService
	Server bridge for ToolEquip. Clients cannot clone tools and have them
	replicate to other players -- a LocalScript cloning a Tool is visible
	only to that client. Clients instead fire RequestToolEquip and this
	service does the actual Equip/Unequip on the server so the handle mesh
	replicates to everyone.

	Remote contract:
	  RequestToolEquip:FireServer("equip",   toolName)
	  RequestToolEquip:FireServer("unequip", toolName)
]]

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ToolEquip = require(ReplicatedStorage:WaitForChild("ToolEquip"))

local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")

-- Get the shared RemoteEvent from EventHub.
local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local remote = EventHub.RequestToolEquip

-- Validate the tool name: must be a string, and must correspond to a real
-- template under ReplicatedStorage.Gliders. Without this, a malicious client
-- could pass arbitrary values; ToolEquip would just warn, but we'd rather
-- drop garbage at the edge.
local function isAllowedTool(toolName)
	if type(toolName) ~= "string" then return false end
	local template = GLIDERS_FOLDER:FindFirstChild(toolName)
	return template ~= nil and template:IsA("Tool")
end

remote.OnServerEvent:Connect(function(player, action, toolName)
	if not player or not player.Parent then return end
	if type(action) ~= "string" then return end
	if not isAllowedTool(toolName) then
		warn("[ToolEquipService] " .. player.Name .. " requested invalid tool: " .. tostring(toolName))
		return
	end

	if action == "equip" then
		ToolEquip.Equip(player, toolName)
	elseif action == "unequip" then
		ToolEquip.Unequip(player, toolName)
	else
		warn("[ToolEquipService] unknown action: " .. action)
	end
end)

-- Clean up any locked tools when a player leaves. ToolEquip already
-- drops its own table entry on PlayerRemoving, but the live clone lives
-- in the character which Roblox destroys automatically, so nothing else
-- is needed here. This comment documents the lifetime for future edits.
