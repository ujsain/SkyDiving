--[[
	PetService  (ServerScriptService.Data.PetSystem.PetService)

	Server-authoritative CRUD for the pet inventory.
	  - AddPet / RemovePet           — inventory mutations
	  - EquipPet / UnequipPet        — toggle pets in world
	  - SpawnPetModel / DespawnPet   — clone/remove 3D models
	  - GetPets                      — full inventory snapshot
]]

local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DataManager = require(ServerScriptService.Data.DataManager)
local PetLib      = require(ReplicatedStorage.PetSystem.Pets.PetLib)
local PetConfig   = require(ReplicatedStorage.PetSystem.Pets.PetConfig)
local EventHub    = require(ReplicatedStorage.EventHub)
local MultiplierService = require(ServerScriptService.Data.PetSystem.MultiplierService)

local PetService = {}

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

local function getProfile(player: Player)
	return DataManager.GetProfile(player)
end

local function nextPetId(profile): string
	profile.Data.PetIdCounter = (profile.Data.PetIdCounter or 0) + 1
	return "pet_" .. profile.Data.PetIdCounter
end

local function petCount(profile): number
	local n = 0
	for _ in profile.Data.Pets do n += 1 end
	return n
end

--------------------------------------------------------------------------------
-- 3D Model spawning
-- Player_Pets folder is created at runtime — do NOT place it manually in Studio.
--------------------------------------------------------------------------------

local playerPetsFolder = workspace:FindFirstChild("Player_Pets")
if not playerPetsFolder then
	playerPetsFolder = Instance.new("Folder")
	playerPetsFolder.Name = "Player_Pets"
	playerPetsFolder.Parent = workspace
end

local function getWorldFolder(player: Player): Folder
	local f = playerPetsFolder:FindFirstChild(player.Name)
	if not f then
		f = Instance.new("Folder")
		f.Name = player.Name
		f.Parent = playerPetsFolder
	end
	return f
end

function PetService.SpawnPetModel(player: Player, petUID: string, defId: string)
	local srcModel = PetLib.GetModel(defId)
	if not srcModel then
		warn("[PetService] No model found for", defId)
		return
	end

	local character = player.Character
	if not character then return end

	local folder = getWorldFolder(player)
	if folder:FindFirstChild(petUID) then return end

	local clone = srcModel:Clone()
	clone.Name = petUID

	-- Scale up fused pets: bigger model for higher multiplier
	local profile = getProfile(player)
	if profile then
		local petData = profile.Data.Pets[petUID]
		local def = PetLib.GetDef(defId)
		if petData and def and petData.Multiplier > def.Multiplier then
			local ratio = petData.Multiplier / math.max(def.Multiplier, 1)
			local scale = 1 + (ratio - 1) * 0.15
			scale = math.clamp(scale, 1, 1.5)
			clone:ScaleTo(scale)
		end
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if rootPart and clone.PrimaryPart then
		clone:PivotTo(rootPart.CFrame * CFrame.new(4, 0, 0))
	end

	clone.Parent = folder
end

function PetService.DespawnPet(player: Player, petUID: string)
	local folder = playerPetsFolder:FindFirstChild(player.Name)
	if not folder then return end
	local model = folder:FindFirstChild(petUID)
	if model then model:Destroy() end
end

function PetService.DespawnAll(player: Player)
	local folder = playerPetsFolder:FindFirstChild(player.Name)
	if folder then folder:Destroy() end
end

--------------------------------------------------------------------------------
-- Inventory CRUD
--------------------------------------------------------------------------------

function PetService.AddPet(player: Player, defId: string): string?
	local profile = getProfile(player)
	if not profile then return nil end

	local def = PetLib.GetDef(defId)
	if not def then
		warn("[PetService] Unknown defId:", defId)
		return nil
	end

	if petCount(profile) >= PetConfig.MAX_PETS then
		warn("[PetService] Inventory full for", player.Name)
		return nil
	end

	local uid = nextPetId(profile)
	profile.Data.Pets[uid] = {
		DefId      = defId,
		Multiplier = def.Multiplier,
		Rarity     = def.Rarity,
		Level      = 1,
	}

	print("[PetService] AddPet", player.Name, uid, defId)
	return uid
end

function PetService.RemovePet(player: Player, petUID: string): boolean
	local profile = getProfile(player)
	if not profile then return false end
	if not profile.Data.Pets[petUID] then return false end

	PetService.UnequipPet(player, petUID)
	profile.Data.Pets[petUID] = nil
	print("[PetService] RemovePet", player.Name, petUID)
	return true
end

function PetService.EquipPet(player: Player, petUID: string): boolean
	local profile = getProfile(player)
	if not profile then return false end

	local petData = profile.Data.Pets[petUID]
	if not petData then return false end

	local equipped = profile.Data.EquippedPets
	for _, id in equipped do
		if id == petUID then return false end
	end

	if #equipped >= PetConfig.MAX_EQUIPPED then return false end

	table.insert(equipped, petUID)
	PetService.SpawnPetModel(player, petUID, petData.DefId)
	print("[PetService] EquipPet", player.Name, petUID)
	return true
end

function PetService.UnequipPet(player: Player, petUID: string): boolean
	local profile = getProfile(player)
	if not profile then return false end

	local equipped = profile.Data.EquippedPets
	for i, id in equipped do
		if id == petUID then
			table.remove(equipped, i)
			PetService.DespawnPet(player, petUID)
			print("[PetService] UnequipPet", player.Name, petUID)
			return true
		end
	end
	return false
end

function PetService.GetPets(player: Player)
	local profile = getProfile(player)
	if not profile then return {}, {} end
	return profile.Data.Pets, profile.Data.EquippedPets
end

--------------------------------------------------------------------------------
-- Respawn equipped pets on character load
--------------------------------------------------------------------------------

local function onCharacterAdded(player: Player)
	local profile = getProfile(player)
	if not profile then return end
	task.wait(0.5)
	for _, petUID in profile.Data.EquippedPets do
		local petData = profile.Data.Pets[petUID]
		if petData then
			PetService.SpawnPetModel(player, petUID, petData.DefId)
		end
	end
end

--------------------------------------------------------------------------------
-- Init
--------------------------------------------------------------------------------

function PetService.Init()
	EventHub.PetRemote.OnServerEvent:Connect(function(player, action, ...)
		if typeof(action) ~= "string" then return end

		if action == "equip" then
			local petUID = ...
			if typeof(petUID) ~= "string" then return end
			PetService.EquipPet(player, petUID)
			local pets, equipped = PetService.GetPets(player)
			EventHub.PetRemote:FireClient(player, "sync", pets, equipped)
			MultiplierService.PushAttribute(player)

		elseif action == "unequip" then
			local petUID = ...
			if typeof(petUID) ~= "string" then return end
			PetService.UnequipPet(player, petUID)
			local pets, equipped = PetService.GetPets(player)
			EventHub.PetRemote:FireClient(player, "sync", pets, equipped)
			MultiplierService.PushAttribute(player)

		elseif action == "delete" then
			local petUID = ...
			if typeof(petUID) ~= "string" then return end
			PetService.RemovePet(player, petUID)
			local pets, equipped = PetService.GetPets(player)
			EventHub.PetRemote:FireClient(player, "sync", pets, equipped)
			MultiplierService.PushAttribute(player)
		end
	end)

	EventHub.PetFunc.OnServerInvoke = function(player, action)
		if action == "getAll" then
			local pets, equipped = PetService.GetPets(player)
			return pets, equipped
		end
		return nil
	end

	DataManager.ProfileReady:Connect(function(player)
		onCharacterAdded(player)
		player.CharacterAdded:Connect(function()
			onCharacterAdded(player)
		end)
		local pets, equipped = PetService.GetPets(player)
		EventHub.PetRemote:FireClient(player, "sync", pets, equipped)
		MultiplierService.PushAttribute(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		PetService.DespawnAll(player)
	end)
end

return PetService