local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ToolEquip = require(ReplicatedStorage:WaitForChild("ToolEquip"))

local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local remote = EventHub.RequestToolEquip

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
