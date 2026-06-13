-- GliderSelectionService DISABLED
-- Replaced by ServerScriptService.Data.ShopService which loads CurrentGlider
-- from the DataStore and handles equip/buy through ShopRemote.
-- Keeping this file as a no-op to preserve history.

--[[ ORIGINAL CODE BELOW (do not re-enable)
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GliderConfig   = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GliderConfig"))
local EventHub       = require(ReplicatedStorage:WaitForChild("EventHub"))
local SetGliderEvent = EventHub.SetGliderEvent

local DEFAULT_GLIDER = GliderConfig.CurrentGlider or "Glider1"

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("CurrentGlider", DEFAULT_GLIDER)
end)

for _, player in ipairs(Players:GetPlayers()) do
	if player:GetAttribute("CurrentGlider") == nil then
		player:SetAttribute("CurrentGlider", DEFAULT_GLIDER)
	end
end

SetGliderEvent.OnServerEvent:Connect(function(player, gliderName)
	player:SetAttribute("CurrentGlider", gliderName)
	print(("[GliderSelectionService] %s -> %s"):format(player.Name, tostring(gliderName)))
end)
--]]
