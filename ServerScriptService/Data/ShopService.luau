local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local Players             = game:GetService("Players")

local DataManager   = require(ServerScriptService.Data.DataManager)
local CoinService   = require(ServerScriptService.Data.CoinService)
local GliderConfig  = require(ReplicatedStorage.Config.GliderConfig)
local EventHub      = require(ReplicatedStorage.EventHub)

local ShopRemote = EventHub.ShopRemote

local ShopService = {}

local function getProfile(player: Player)
	return DataManager.GetProfile(player)
end

local function getOwnedSet(profile): { [string]: boolean }
	return GliderConfig.ToOwnedSet(profile.Data.OwnedGliders)
end

local function ownsGlider(profile, gliderName: string): boolean
	for _, name in ipairs(profile.Data.OwnedGliders) do
		if name == gliderName then return true end
	end
	return false
end

local function pushAttributes(player: Player, profile)
	local owned = table.concat(profile.Data.OwnedGliders, ",")
	player:SetAttribute("OwnedGliders", owned)
	player:SetAttribute("CurrentGlider", profile.Data.CurrentGlider)
end

function ShopService.GetOwned(player: Player): { string }
	local profile = getProfile(player)
	if not profile then return {} end
	return profile.Data.OwnedGliders
end

function ShopService.GetEquipped(player: Player): string
	local profile = getProfile(player)
	if not profile then return "Umbrella" end
	return profile.Data.CurrentGlider
end

function ShopService.Buy(player: Player, gliderName: string): { success: boolean, reason: string }
	print(("[ShopService.Buy] %s | requested glider=%s | realCoins=%d"):format(player.Name, tostring(gliderName), CoinService.GetBalance(player)))
	if typeof(gliderName) ~= "string" then
		return { success = false, reason = "invalid" }
	end

	local itemData = GliderConfig.GetItem(gliderName)
	if not itemData then
		return { success = false, reason = "invalid" }
	end

	local profile = getProfile(player)
	if not profile then
		return { success = false, reason = "no_data" }
	end

	if ownsGlider(profile, gliderName) then
		return { success = false, reason = "already_owned" }
	end

	local ownedSet = getOwnedSet(profile)
	if not GliderConfig.IsUnlocked(gliderName, ownedSet) then
		return { success = false, reason = "locked" }
	end

	print(("[ShopService.Buy] %s | glider=%s price=%d | attempting spend"):format(player.Name, gliderName, itemData.price))
	if itemData.price > 0 then
		local newBalance = CoinService.Spend(player, itemData.price, "ShopPurchase")
		if not newBalance then
			print(("[ShopService.Buy] %s | FAIL not_enough for glider=%s price=%d"):format(player.Name, gliderName, itemData.price))
			return { success = false, reason = "not_enough" }
		end
	end
	print(("[ShopService.Buy] %s | OK purchased glider=%s"):format(player.Name, gliderName))

	table.insert(profile.Data.OwnedGliders, gliderName)

	profile.Data.CurrentGlider = gliderName

	pushAttributes(player, profile)

	print(("[ShopService] %s bought %s"):format(player.Name, gliderName))
	return { success = true, reason = "purchased" }
end

function ShopService.Equip(player: Player, gliderName: string): { success: boolean, reason: string }
	if typeof(gliderName) ~= "string" then
		return { success = false, reason = "invalid" }
	end

	local itemData = GliderConfig.GetItem(gliderName)
	if not itemData then
		return { success = false, reason = "invalid" }
	end

	local profile = getProfile(player)
	if not profile then
		return { success = false, reason = "no_data" }
	end

	if not ownsGlider(profile, gliderName) then
		return { success = false, reason = "not_owned" }
	end

	profile.Data.CurrentGlider = gliderName
	pushAttributes(player, profile)

	print(("[ShopService] %s equipped %s"):format(player.Name, gliderName))
	return { success = true, reason = "equipped" }
end

function ShopService.Init()
	DataManager.ProfileReady:Connect(function(player)
		local profile = DataManager.GetProfile(player)
		if profile then pushAttributes(player, profile) end
	end)

	ShopRemote.OnServerEvent:Connect(function(player, action, ...)
		if typeof(action) ~= "string" then return end

		if action == "buy" then
			local gliderName = ...
			local result = ShopService.Buy(player, gliderName)
			ShopRemote:FireClient(player, "buyResult", result)

		elseif action == "equip" then
			local gliderName = ...
			local result = ShopService.Equip(player, gliderName)
			ShopRemote:FireClient(player, "equipResult", result)
		end
	end)
end

return ShopService
