--[[
	PlaneUnlockService (ServerScriptService.Data.PlaneUnlockService)

	Manages per-player plane unlocks.
	  - Syncs owned planes to each client on join
	  - Handles purchase requests (validates coins, deducts, saves)
	  - Exposes isUnlocked(player, planeName) for PlaneSystem

	Data key format:  "MapName_PlaneName"  (e.g. "Map1_Fighter Jet")
	A plane with PlanePrice == 0 is always unlocked for everyone.
]]--

local Players            = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")

local DataManager = require(ServerScriptService.Data.DataManager)
local CoinService = require(ServerScriptService.Data.CoinService)
local EventHub    = require(ReplicatedStorage.EventHub)

local PlaneUnlockService = {}

-- In-memory cache: player -> { ["Map1_FighterJet"] = true, ... }
local cache = {}

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

--- Returns the active map name from the workspace attribute set by MapService.
local function getMapName(): string
	return workspace:GetAttribute("ActiveMapName") or "Map1"
end

--- Builds the data key for a plane on the current map.
local function makeKey(planeName: string): string
	return getMapName() .. "_" .. planeName
end

--- Returns the PlanePrice IntValue from a plane model, or 0.
local function readPrice(planeModel): number
	local priceObj = planeModel:FindFirstChild("PlanePrice")
	if priceObj and priceObj:IsA("IntValue") then
		return priceObj.Value
	end
	return 0
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

--- Check if a player has unlocked a plane.  Free planes (price 0) always
--- return true without checking the dictionary.
function PlaneUnlockService.isUnlocked(player: Player, planeName: string, price: number): boolean
	if price == 0 then return true end
	local set = cache[player]
	if not set then return false end
	return set[makeKey(planeName)] == true
end

--- Returns the full set of unlocked plane keys for a player.
function PlaneUnlockService.getOwnedSet(player: Player)
	return cache[player] or {}
end

--- Send the full unlock set to a specific client.
local function syncToClient(player: Player)
	local set = cache[player] or {}
	EventHub.PlaneUnlockSync:FireClient(player, set)

	-- Mirror "owns at least one purchased plane" onto a Player attribute so
	-- clients (e.g. the PlaneUnlock tutorial) can read it reliably on join and
	-- after any purchase, without racing the sync remote. The set only ever
	-- contains paid unlocks, so non-empty == has bought a plane.
	local ownsAny = false
	for _ in pairs(set) do ownsAny = true break end
	player:SetAttribute("OwnsAnyPlane", ownsAny)
end

--------------------------------------------------------------------------------
-- Wiring (called once from DataInit)
--------------------------------------------------------------------------------
function PlaneUnlockService.Init()
	-- When a profile is ready, cache and sync unlocks.
	DataManager.ProfileReady:Connect(function(player)
		local profile = DataManager.GetProfile(player)
		if not profile then return end
		cache[player] = profile.Data.UnlockedPlanes or {}
		syncToClient(player)
	end)

	-- Purchase request from client.
	EventHub.PlaneUnlockRequest.OnServerEvent:Connect(function(player, planeName)
		if typeof(planeName) ~= "string" then return end
		if planeName == "" then return end

		local profile = DataManager.GetProfile(player)
		if not profile then return end

		local key = makeKey(planeName)

		-- Already owned?
		if cache[player] and cache[player][key] then
			syncToClient(player)
			return
		end

		-- Find the plane model in workspace to read its price.
		-- Planes live under Workspace.__ActiveMap somewhere with tag "CutscenePlane".
		local CollectionService = game:GetService("CollectionService")
		local price = nil
		for _, planeModel in ipairs(CollectionService:GetTagged("CutscenePlane")) do
			if planeModel.Name == planeName and planeModel:IsDescendantOf(workspace) then
				price = readPrice(planeModel)
				break
			end
		end

		if not price then
			warn("[PlaneUnlockService] Plane not found: " .. planeName)
			return
		end

		if price <= 0 then
			-- Free plane, just mark it.
			profile.Data.UnlockedPlanes[key] = true
			cache[player][key] = true
			syncToClient(player)
			return
		end

		-- Try to spend coins.
		local newBalance = CoinService.Spend(player, price, "PlaneUnlock")
		if not newBalance then
			-- Not enough coins — client should already prevent this but just in case.
			warn("[PlaneUnlockService] Not enough coins for", player.Name, planeName)
			return
		end

		-- Save unlock.
		profile.Data.UnlockedPlanes[key] = true
		if not cache[player] then cache[player] = {} end
		cache[player][key] = true

		print("[PlaneUnlockService]", player.Name, "unlocked", planeName, "for", price, "coins")
		syncToClient(player)
	end)

	-- Cleanup on leave.
	Players.PlayerRemoving:Connect(function(player)
		cache[player] = nil
	end)
end

return PlaneUnlockService