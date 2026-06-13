--[[
	ShopService  (server — ServerScriptService.Data.ShopService)

	All shop logic lives here — purchase validation, ownership
	persistence, equip handling, and client remote handling.

	Follows the same pattern as CoinService:
	  • Raw data mutations through DataManager.GetProfile()
	  • Full server-side validation (never trust the client)
	  • Pushes player attributes so clients can read state
	  • Uses CoinService.Spend for coin deduction

	Usage from any server Script:
	    local ShopService = require(ServerScriptService.Data.ShopService)
	    ShopService.Buy(player, "Balloon")
	    ShopService.Equip(player, "Umbrella")
	    ShopService.GetOwned(player)
]]--

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local Players             = game:GetService("Players")

local DataManager   = require(ServerScriptService.Data.DataManager)
local CoinService   = require(ServerScriptService.Data.CoinService)
local GliderConfig  = require(ReplicatedStorage.Config.GliderConfig)
local EventHub      = require(ReplicatedStorage.EventHub)

local ShopRemote = EventHub.ShopRemote

local ShopService = {}

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

local function getProfile(player: Player)
	return DataManager.GetProfile(player)
end

--- Build an ownedSet from a player's profile data.
local function getOwnedSet(profile): { [string]: boolean }
	return GliderConfig.ToOwnedSet(profile.Data.OwnedGliders)
end

--- Does the player own a specific glider?
local function ownsGlider(profile, gliderName: string): boolean
	for _, name in ipairs(profile.Data.OwnedGliders) do
		if name == gliderName then return true end
	end
	return false
end

--- Push shop-related attributes to the Player so clients can read them.
local function pushAttributes(player: Player, profile)
	-- OwnedGliders as comma-separated string (attributes can't hold tables)
	local owned = table.concat(profile.Data.OwnedGliders, ",")
	player:SetAttribute("OwnedGliders", owned)
	player:SetAttribute("CurrentGlider", profile.Data.CurrentGlider)
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

--- Returns the list of owned glider names, or empty table.
function ShopService.GetOwned(player: Player): { string }
	local profile = getProfile(player)
	if not profile then return {} end
	return profile.Data.OwnedGliders
end

--- Returns the currently equipped glider name.
function ShopService.GetEquipped(player: Player): string
	local profile = getProfile(player)
	if not profile then return "Umbrella" end
	return profile.Data.CurrentGlider
end

--- Attempt to buy a glider. Validates everything server-side.
--- Returns { success: boolean, reason: string }
function ShopService.Buy(player: Player, gliderName: string): { success: boolean, reason: string }
	print(("[ShopService.Buy] %s | requested glider=%s | realCoins=%d"):format(player.Name, tostring(gliderName), CoinService.GetBalance(player)))
	-- Type validation
	if typeof(gliderName) ~= "string" then
		return { success = false, reason = "invalid" }
	end

	-- Does this glider exist in the shop?
	local itemData = GliderConfig.GetItem(gliderName)
	if not itemData then
		return { success = false, reason = "invalid" }
	end

	local profile = getProfile(player)
	if not profile then
		return { success = false, reason = "no_data" }
	end

	-- Already owned?
	if ownsGlider(profile, gliderName) then
		return { success = false, reason = "already_owned" }
	end

	-- Linear unlock check: previous item must be owned
	local ownedSet = getOwnedSet(profile)
	if not GliderConfig.IsUnlocked(gliderName, ownedSet) then
		return { success = false, reason = "locked" }
	end

	-- Try to spend coins (CoinService handles validation + balance check)
	print(("[ShopService.Buy] %s | glider=%s price=%d | attempting spend"):format(player.Name, gliderName, itemData.price))
	if itemData.price > 0 then
		local newBalance = CoinService.Spend(player, itemData.price, "ShopPurchase")
		if not newBalance then
			print(("[ShopService.Buy] %s | FAIL not_enough for glider=%s price=%d"):format(player.Name, gliderName, itemData.price))
			return { success = false, reason = "not_enough" }
		end
	end
	print(("[ShopService.Buy] %s | OK purchased glider=%s"):format(player.Name, gliderName))

	-- Grant ownership
	table.insert(profile.Data.OwnedGliders, gliderName)

	-- Auto-equip after purchase
	profile.Data.CurrentGlider = gliderName

	pushAttributes(player, profile)

	print(("[ShopService] %s bought %s"):format(player.Name, gliderName))
	return { success = true, reason = "purchased" }
end

--- Equip an already-owned glider.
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

--------------------------------------------------------------------------------
-- Wiring (called once from DataInit)
--------------------------------------------------------------------------------
function ShopService.Init()
	-- When a profile loads, push initial shop attributes
	DataManager.ProfileReady:Connect(function(player)
		local profile = DataManager.GetProfile(player)
		if profile then pushAttributes(player, profile) end
	end)

	-- Handle client requests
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