--[[
	WorldUnlockService (ServerScriptService.Data.WorldUnlockService)

	Owns all world unlock logic:
	  - IsUnlocked(player, placeId)    -> bool
	  - TryUnlock(player, placeId)     -> bool  (deducts trophies, saves, syncs)
	  - SyncToClient(player)           -> fires WorldUnlockSync with current state
	  - Init()                         -> wires remotes + ProfileReady
]]

local Players             = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")

local DataManager = require(ServerScriptService.Data.DataManager)
local EventHub    = require(ReplicatedStorage.EventHub)
local WorldConfig = require(ReplicatedStorage.Config.WorldConfig)

local WorldUnlockService = {}

--------------------------------------------------------------------------------
-- Build a quick lookup from WorldConfig: placeId -> entry
--------------------------------------------------------------------------------
local configByPlaceId: { [number]: any } = {}
for _, entry in ipairs(WorldConfig) do
	configByPlaceId[entry.placeId] = entry
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

--- Returns true if the player may travel to this placeId.
--- Free if: entry.isDefault == true  OR  entry.trophyCost == 0  OR  placeId is in UnlockedWorlds.
function WorldUnlockService.IsUnlocked(player: Player, placeId: number): boolean
	local entry = configByPlaceId[placeId]
	if not entry then return false end  -- unknown world, always deny

	-- Free worlds never need unlocking
	if entry.isDefault or entry.trophyCost == 0 then return true end

	local profile = DataManager.GetProfile(player)
	if not profile then return false end

	-- Check saved unlock list
	local unlocked = profile.Data.UnlockedWorlds
	if not unlocked then return false end
	for _, id in ipairs(unlocked) do
		if id == placeId then return true end
	end
	return false
end

--- Build the unlocked lookup table to send to the client.
--- Format: { [tostring(placeId)] = true }
local function buildUnlockTable(profile): { [string]: boolean }
	local t = {}
	-- Mark free/default worlds as always unlocked
	for _, entry in ipairs(WorldConfig) do
		if entry.isDefault or entry.trophyCost == 0 then
			t[tostring(entry.placeId)] = true
		end
	end
	-- Mark purchased worlds
	local unlocked = profile.Data.UnlockedWorlds or {}
	for _, placeId in ipairs(unlocked) do
		t[tostring(placeId)] = true
	end
	return t
end

--- Fire the sync remote so the client knows their current unlock state.
function WorldUnlockService.SyncToClient(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	EventHub.WorldUnlockSync:FireClient(player, buildUnlockTable(profile))
end

--- Attempt to purchase a world unlock with trophies.
--- Returns true on success, false if can't afford / already owned / invalid.
function WorldUnlockService.TryUnlock(player: Player, placeId: number): boolean
	if typeof(placeId) ~= "number" then return false end

	local entry = configByPlaceId[placeId]
	if not entry then
		warn("[WorldUnlockService] Unknown placeId", placeId, "from", player.Name)
		return false
	end

	-- Already free
	if entry.isDefault or entry.trophyCost == 0 then return false end

	-- Already owned
	if WorldUnlockService.IsUnlocked(player, placeId) then
		warn("[WorldUnlockService] Already unlocked", entry.name, "for", player.Name)
		return false
	end

	-- Deduct trophies
	local ok = DataManager.DeductTrophies(player, entry.trophyCost)
	if not ok then
		warn("[WorldUnlockService] Not enough trophies for", player.Name,
			"needs", entry.trophyCost,
			"has", player:GetAttribute("Trophies") or 0)
		return false
	end

	-- Save to profile
	local profile = DataManager.GetProfile(player)
	if not profile then return false end
	if not profile.Data.UnlockedWorlds then
		profile.Data.UnlockedWorlds = {}
	end
	table.insert(profile.Data.UnlockedWorlds, placeId)

	print("[WorldUnlockService]", player.Name, "unlocked", entry.name)

	-- Sync updated state back to client
	WorldUnlockService.SyncToClient(player)
	return true
end

--------------------------------------------------------------------------------
-- Wiring
--------------------------------------------------------------------------------
function WorldUnlockService.Init()
	-- Sync each player as soon as their profile is ready
	DataManager.ProfileReady:Connect(function(player: Player)
		WorldUnlockService.SyncToClient(player)
	end)

	-- Handle unlock purchase requests from clients
	EventHub.WorldUnlockRequest.OnServerEvent:Connect(function(player: Player, placeId: number)
		WorldUnlockService.TryUnlock(player, placeId)
	end)
end

return WorldUnlockService