--[[
	FuseService  (ServerScriptService.Data.PetSystem.FuseService)

	Server-authoritative pet fusion.
	  - Select 1-5 pets of the same DefId AND same Multiplier
	  - Each pet = +20% success chance
	  - Success: all consumed, 1 new pet with 15% higher multiplier
	  - Failure: all consumed, nothing returned
	  - Multiplier capped by per-pet MaxMultiplier from PetLib
]]

local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DataManager = require(ServerScriptService.Data.DataManager)
local PetService  = require(ServerScriptService.Data.PetSystem.PetService)
local PetLib      = require(ReplicatedStorage.PetSystem.Pets.PetLib)
local PetConfig   = require(ReplicatedStorage.PetSystem.Pets.PetConfig)
local EventHub    = require(ReplicatedStorage.EventHub)

local FuseService = {}

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

local function getProfile(player: Player)
	return DataManager.GetProfile(player)
end

local function isEquipped(profile, petUID: string): boolean
	for _, id in profile.Data.EquippedPets do
		if id == petUID then return true end
	end
	return false
end

local function nextPetId(profile): string
	profile.Data.PetIdCounter = (profile.Data.PetIdCounter or 0) + 1
	return "pet_" .. profile.Data.PetIdCounter
end

--------------------------------------------------------------------------------
-- Cooldown
--------------------------------------------------------------------------------

local FUSE_COOLDOWN = 1.5
local lastFuseTime: { [Player]: number } = {}

local function isOnCooldown(player: Player): boolean
	local last = lastFuseTime[player]
	if not last then return false end
	return (tick() - last) < FUSE_COOLDOWN
end

--------------------------------------------------------------------------------
-- Core fuse logic
--------------------------------------------------------------------------------

function FuseService.Fuse(player: Player, petUIDs: { string })
	-- Cooldown check
	if isOnCooldown(player) then
		return { success = false, error = "Cooldown" }
	end

	local profile = getProfile(player)
	if not profile then
		return { success = false, error = "No profile" }
	end

	-- Validate count
	if type(petUIDs) ~= "table" then
		return { success = false, error = "Invalid input" }
	end

	local count = #petUIDs
	if count < 1 or count > PetConfig.FUSE_MAX_SACRIFICE then
		return { success = false, error = "Invalid selection count" }
	end

	-- Validate all pets exist, none equipped, all same DefId + same Multiplier
	local firstDefId = nil
	local firstMult  = nil
	local seenUIDs   = {}

	for _, uid in petUIDs do
		if typeof(uid) ~= "string" then
			return { success = false, error = "Invalid UID" }
		end

		-- No duplicates
		if seenUIDs[uid] then
			return { success = false, error = "Duplicate pet" }
		end
		seenUIDs[uid] = true

		local petData = profile.Data.Pets[uid]
		if not petData then
			return { success = false, error = "Pet not found" }
		end

		if isEquipped(profile, uid) then
			return { success = false, error = "Cannot fuse equipped pet" }
		end

		if not firstDefId then
			firstDefId = petData.DefId
			firstMult  = petData.Multiplier
		elseif petData.DefId ~= firstDefId or petData.Multiplier ~= firstMult then
			return { success = false, error = "Pets must be same type and multiplier" }
		end
	end

	-- Check MaxMultiplier cap
	local def = PetLib.GetDef(firstDefId)
	if not def then
		return { success = false, error = "Unknown pet type" }
	end

	local newMultiplier = math.floor(firstMult * (1 + PetConfig.FUSE_MULTIPLIER_RATE))
	-- Ensure at least +1 so fusion always makes progress
	if newMultiplier <= firstMult then
		newMultiplier = firstMult + 1
	end
	-- Cap at max
	if newMultiplier > def.MaxMultiplier then
		newMultiplier = def.MaxMultiplier
	end

	-- If already at cap, reject
	if firstMult >= def.MaxMultiplier then
		return { success = false, error = "Already at max multiplier" }
	end

	-- Set cooldown
	lastFuseTime[player] = tick()

	-- Roll for success
	local chance = count * PetConfig.FUSE_CHANCE_PER_PET
	local roll = math.random(1, 100)
	local succeeded = roll <= chance

	-- Remove ALL selected pets regardless of outcome
	for _, uid in petUIDs do
		PetService.UnequipPet(player, uid)  -- safety, in case somehow equipped
		profile.Data.Pets[uid] = nil
	end

	if succeeded then
		-- Create upgraded pet
		local newUID = nextPetId(profile)
		profile.Data.Pets[newUID] = {
			DefId      = firstDefId,
			Multiplier = newMultiplier,
			Rarity     = def.Rarity,
			Level      = 1,
		}
		print("[FuseService] SUCCESS", player.Name, firstDefId, "x"..firstMult, "->", "x"..newMultiplier, "("..count.." pets consumed)")
		return {
			success       = true,
			newPetUID     = newUID,
			newMultiplier = newMultiplier,
			defId         = firstDefId,
			consumed      = count,
		}
	else
		print("[FuseService] FAILED", player.Name, firstDefId, "x"..firstMult, "("..count.." pets destroyed)")
		return {
			success  = false,
			error    = "Fusion failed",
			consumed = count,
			defId    = firstDefId,
		}
	end
end

--------------------------------------------------------------------------------
-- Init
--------------------------------------------------------------------------------

function FuseService.Init()
	EventHub.FuseRemote.OnServerEvent:Connect(function(player, action, ...)
		if typeof(action) ~= "string" then return end

		if action == "fuse" then
			local petUIDs = ...
			if type(petUIDs) ~= "table" then return end

			local result = FuseService.Fuse(player, petUIDs)
			EventHub.FuseRemote:FireClient(player, "fuseResult", result)

			-- Sync inventory
			local pets, equipped = PetService.GetPets(player)
			EventHub.PetRemote:FireClient(player, "sync", pets, equipped)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastFuseTime[player] = nil
	end)

	print("[FuseService] Ready")
end

return FuseService