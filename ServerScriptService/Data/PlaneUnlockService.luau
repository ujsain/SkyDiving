local Players            = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")

local DataManager = require(ServerScriptService.Data.DataManager)
local CoinService = require(ServerScriptService.Data.CoinService)
local EventHub    = require(ReplicatedStorage.EventHub)

local PlaneUnlockService = {}

local cache = {}

local function getMapName(): string
	return workspace:GetAttribute("ActiveMapName") or "Map1"
end

local function makeKey(planeName: string): string
	return getMapName() .. "_" .. planeName
end

local function readPrice(planeModel): number
	local priceObj = planeModel:FindFirstChild("PlanePrice")
	if priceObj and priceObj:IsA("IntValue") then
		return priceObj.Value
	end
	return 0
end

function PlaneUnlockService.isUnlocked(player: Player, planeName: string, price: number): boolean
	if price == 0 then return true end
	local set = cache[player]
	if not set then return false end
	return set[makeKey(planeName)] == true
end

function PlaneUnlockService.getOwnedSet(player: Player)
	return cache[player] or {}
end

local function syncToClient(player: Player)
	local set = cache[player] or {}
	EventHub.PlaneUnlockSync:FireClient(player, set)

	local ownsAny = false
	for _ in pairs(set) do ownsAny = true break end
	player:SetAttribute("OwnsAnyPlane", ownsAny)
end

function PlaneUnlockService.Init()
	DataManager.ProfileReady:Connect(function(player)
		local profile = DataManager.GetProfile(player)
		if not profile then return end
		cache[player] = profile.Data.UnlockedPlanes or {}
		syncToClient(player)
	end)

	EventHub.PlaneUnlockRequest.OnServerEvent:Connect(function(player, planeName)
		if typeof(planeName) ~= "string" then return end
		if planeName == "" then return end

		local profile = DataManager.GetProfile(player)
		if not profile then return end

		local key = makeKey(planeName)

		if cache[player] and cache[player][key] then
			syncToClient(player)
			return
		end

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
			profile.Data.UnlockedPlanes[key] = true
			cache[player][key] = true
			syncToClient(player)
			return
		end

		local newBalance = CoinService.Spend(player, price, "PlaneUnlock")
		if not newBalance then
			warn("[PlaneUnlockService] Not enough coins for", player.Name, planeName)
			return
		end

		profile.Data.UnlockedPlanes[key] = true
		if not cache[player] then cache[player] = {} end
		cache[player][key] = true

		print("[PlaneUnlockService]", player.Name, "unlocked", planeName, "for", price, "coins")
		syncToClient(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		cache[player] = nil
	end)
end

return PlaneUnlockService
