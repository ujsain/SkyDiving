--[[
	ToolEquip
	---------
	Force-equips a glider tool onto a player and holds it in their hand
	until Unequip is called. The player cannot drop it via Backspace or
	by switching hotbar slots.

	Tools live as templates in ReplicatedStorage.Gliders. Each Equip clones
	the template into the player's Backpack; each Unequip destroys that
	clone. The template itself is never moved, so multiple players can
	equip the same tool concurrently.

	*** SERVER-ONLY ***
	This module must only be called from server scripts. Cloning a Tool
	from a LocalScript does not replicate -- other players would not see
	the handle mesh. Clients should fire the RequestToolEquip RemoteEvent
	in ReplicatedStorage.EventHub instead; ToolEquipService on the
	server will call through to this module.

	API:
	  ToolEquip.Equip(player, toolName)    -- clone, equip, and lock
	  ToolEquip.Unequip(player, toolName)  -- unlock and destroy the clone
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")

assert(RunService:IsServer(), "ToolEquip must be required on the server. Clients should fire the RequestToolEquip RemoteEvent instead.")

-- Templates for every glider tool in the game. Never mutated at runtime.
local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")

local ToolEquip = {}

-- lockedTools[player][toolName] = { tool = Tool, connection = RBXScriptConnection }
-- Records the live clone and its re-equip watcher so Unequip can release both.
local lockedTools = {}

-- Clones the named template, equips the clone on the player's character,
-- and installs an AncestryChanged watcher that snaps it back to the
-- character if anything tries to remove it.
function ToolEquip.Equip(player, toolName)
	local character = player.Character or player.CharacterAdded:Wait()
	local humanoid = character:WaitForChild("Humanoid")

	-- Already locked for this player: bail out. Without this guard a
	-- second call would orphan the first clone and leak its watcher
	-- connection (the entry in lockedTools would be overwritten).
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

	-- CanBeDropped only suppresses the Backspace-to-drop shortcut. Hotbar
	-- number keys and programmatic reparenting still work on their own --
	-- the watcher below is what actually enforces the lock.
	tool.CanBeDropped = false

	local connection
	connection = tool.AncestryChanged:Connect(function(_, parent)
		-- Snap the tool back into the character whenever something moves
		-- it out. The character.Parent check lets a real Destroy (on
		-- respawn, or during Unequip) go through instead of fighting it.
		if parent ~= character and character.Parent then
			tool.Parent = character
		end
	end)

	-- Record the clone + watcher so Unequip can release both.
	lockedTools[player] = lockedTools[player] or {}
	lockedTools[player][toolName] = {
		tool = tool,
		connection = connection,
	}
end

-- Releases the re-equip watcher and destroys the clone. The template
-- in ReplicatedStorage.Gliders is left untouched and stays available
-- for future Equip calls (by this or any other player).
function ToolEquip.Unequip(player, toolName)
	local entry = lockedTools[player] and lockedTools[player][toolName]
	if not entry then
		warn("ToolEquip.Unequip: '" .. toolName .. "' is not locked for " .. player.Name)
		return
	end

	-- Disconnect the re-equip watcher FIRST so it doesn't fight us when the
	-- tool moves out of the character.
	if entry.connection then
		entry.connection:Disconnect()
	end

	local tool = entry.tool
	lockedTools[player][toolName] = nil

	if not tool then return end

	-- With Deferred signal behavior (Roblox default), calling Destroy on a
	-- tool while it's equipped tears down the tool's descendant LocalScripts
	-- BEFORE their Unequipped/Destroying handlers run. Any state those
	-- scripts owned (e.g. an AnimationTrack loaded onto the Humanoid's
	-- Animator, which outlives the tool) then leaks. So: move the tool to
	-- the Backpack first -- this fires Unequipped while the tool's scripts
	-- are still alive -- and destroy on the next frame.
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

-- Drop our reference when a player leaves. The clone and its watcher
-- are garbage-collected with the character, so clearing the table is
-- all we need to do here.
game.Players.PlayerRemoving:Connect(function(player)
	lockedTools[player] = nil
end)

return ToolEquip