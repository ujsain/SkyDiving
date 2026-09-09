local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")

assert(RunService:IsServer(), "ToolEquip must be required on the server. Clients should fire the RequestToolEquip RemoteEvent instead.")

local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")

local ToolEquip = {}

local lockedTools = {}

function ToolEquip.Equip(player, toolName)
	local character = player.Character or player.CharacterAdded:Wait()
	local humanoid = character:WaitForChild("Humanoid")

	if lockedTools[player] and lockedTools[player][toolName] then
		return
	end

	local template = GLIDERS_FOLDER:FindFirstChild(toolName)
	if not template then
		warn("ToolEquip.Equip: Tool '" .. toolName .. "' not found in Gliders folder for " .. player.Name)
		return
	end

	local tool = template:Clone()
	tool.Parent = player.Backpack
	humanoid:EquipTool(tool)

	tool.CanBeDropped = false

	local connection
	connection = tool.AncestryChanged:Connect(function(_, parent)
		if parent ~= character and character.Parent then
			tool.Parent = character
		end
	end)

	lockedTools[player] = lockedTools[player] or {}
	lockedTools[player][toolName] = {
		tool = tool,
		connection = connection,
	}
end

function ToolEquip.Unequip(player, toolName)
	local entry = lockedTools[player] and lockedTools[player][toolName]
	if not entry then
		warn("ToolEquip.Unequip: '" .. toolName .. "' is not locked for " .. player.Name)
		return
	end

	if entry.connection then
		entry.connection:Disconnect()
	end

	local tool = entry.tool
	lockedTools[player][toolName] = nil

	if not tool then return end

	local character = tool.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and tool.Parent == character then
		humanoid:UnequipTools()
	end

	task.defer(function()
		if tool and tool.Parent then
			tool:Destroy()
		end
	end)
end

game.Players.PlayerRemoving:Connect(function(player)
	lockedTools[player] = nil
end)

return ToolEquip
