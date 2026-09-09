local Players             = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")

local DataManager = require(ServerScriptService.Data.DataManager)
local EventHub    = require(ReplicatedStorage.EventHub)
local WorldConfig = require(ReplicatedStorage.Config.WorldConfig)

local WorldUnlockService = {}

local configByPlaceId: { [number]: any } = {}
for _, entry in ipairs(WorldConfig) do
	configByPlaceId[entry.placeId] = entry
end

function WorldUnlockService.IsUnlocked(player: Player, placeId: number): boolean
	local entry = configByPlaceId[placeId]
	if not entry then return false end

	if entry.isDefault or entry.trophyCost == 0 then return true end

	local profile = DataManager.GetProfile(player)
	if not profile then return false end

	local unlocked = profile.Data.UnlockedWorlds
	if not unlocked then return false end
	for _, id in ipairs(unlocked) do
		if id == placeId then return true end
	end
	return false
end

local function buildUnlockTable(profile): { [string]: boolean }
	local t = {}
	for _, entry in ipairs(WorldConfig) do
		if entry.isDefault or entry.trophyCost == 0 then
			t[tostring(entry.placeId)] = true
		end
	end
	local unlocked = profile.Data.UnlockedWorlds or {}
	for _, placeId in ipairs(unlocked) do
		t[tostring(placeId)] = true
	end
	return t
end

function WorldUnlockService.SyncToClient(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	EventHub.WorldUnlockSync:FireClient(player, buildUnlockTable(profile))
end

function WorldUnlockService.TryUnlock(player: Player, placeId: number): boolean
	if typeof(placeId) ~= "number" then return false end

	local entry = configByPlaceId[placeId]
	if not entry then
		warn("[WorldUnlockService] Unknown placeId", placeId, "from", player.Name)
		return false
	end

	if entry.isDefault or entry.trophyCost == 0 then return false end

	if WorldUnlockService.IsUnlocked(player, placeId) then
		warn("[WorldUnlockService] Already unlocked", entry.name, "for", player.Name)
		return false
	end

	local ok = DataManager.DeductTrophies(player, entry.trophyCost)
	if not ok then
		warn("[WorldUnlockService] Not enough trophies for", player.Name,
			"needs", entry.trophyCost,
			"has", player:GetAttribute("Trophies") or 0)
		return false
	end

	local profile = DataManager.GetProfile(player)
	if not profile then return false end
	if not profile.Data.UnlockedWorlds then
		profile.Data.UnlockedWorlds = {}
	end
	table.insert(profile.Data.UnlockedWorlds, placeId)

	print("[WorldUnlockService]", player.Name, "unlocked", entry.name)

	WorldUnlockService.SyncToClient(player)
	return true
end

function WorldUnlockService.Init()
	DataManager.ProfileReady:Connect(function(player: Player)
		WorldUnlockService.SyncToClient(player)
	end)

	EventHub.WorldUnlockRequest.OnServerEvent:Connect(function(player: Player, placeId: number)
		WorldUnlockService.TryUnlock(player, placeId)
	end)
end

return WorldUnlockService
