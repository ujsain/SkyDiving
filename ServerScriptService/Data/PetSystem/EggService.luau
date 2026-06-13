--[[
	EggService  (ServerScriptService.Data.PetSystem.EggService)
]]

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local CollectionService   = game:GetService("CollectionService")
local Players             = game:GetService("Players")

local DataManager  = require(ServerScriptService.Data.DataManager)
local CoinService  = require(ServerScriptService.Data.CoinService)
local PetService   = require(ServerScriptService.Data.PetSystem.PetService)
local PetConfig    = require(ReplicatedStorage.PetSystem.Pets.PetConfig)
local EventHub     = require(ReplicatedStorage.EventHub)
local CoinStringParsor = require(ReplicatedStorage.Coins.CoinStringParsor)

local EggService = {}

local eggRegistry: { [string]: any } = {}

-- Live connections keeping each egg's PriceLabel in sync with its Price value.
local priceConns: { [Instance]: RBXScriptConnection } = {}

-- Find the egg's PriceLabel (Egg > EggGUI > PriceLabel) and write the formatted price.
local function updatePriceLabel(obj: Instance, price: number)
	local label = obj:FindFirstChild("PriceLabel", true)
	if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
		label.Text = CoinStringParsor.Format(price)
	end
end

local function registerEgg(obj)
	local eggIdVal   = obj:FindFirstChild("EggId")
	local priceVal   = obj:FindFirstChild("Price")
	local lootFolder = obj:FindFirstChild("LootTable")
	if not (eggIdVal and priceVal and lootFolder) then return end

	local eggId       = eggIdVal.Value
	local currencyVal = obj:FindFirstChild("Currency")
	local lootTable   = {}

	for _, entry in lootFolder:GetChildren() do
		if entry:IsA("IntValue") or entry:IsA("NumberValue") then
			table.insert(lootTable, { DefId = entry.Name, Weight = entry.Value })
		end
	end

	eggRegistry[eggId] = {
		Cost      = priceVal.Value,
		Currency  = currencyVal and currencyVal.Value or "Coins",
		LootTable = lootTable,
	}
	-- Drive the in-world PriceLabel from the Price value (was set manually before),
	-- and keep it (plus the hatch cost) live if the Price value is edited at runtime.
	updatePriceLabel(obj, priceVal.Value)
	if priceConns[obj] then priceConns[obj]:Disconnect() end
	priceConns[obj] = priceVal:GetPropertyChangedSignal("Value"):Connect(function()
		if eggRegistry[eggId] then eggRegistry[eggId].Cost = priceVal.Value end
		updatePriceLabel(obj, priceVal.Value)
	end)

	print("[EggService] Registered egg:", eggId, "cost=", priceVal.Value, "pets=", #lootTable)
end

local function unregisterEgg(obj)
	if priceConns[obj] then
		priceConns[obj]:Disconnect()
		priceConns[obj] = nil
	end
	local eggIdVal = obj:FindFirstChild("EggId")
	if eggIdVal then
		eggRegistry[eggIdVal.Value] = nil
		print("[EggService] Unregistered egg:", eggIdVal.Value)
	end
end

local function rollLootTable(lootTable): string?
	if #lootTable == 0 then return nil end
	local totalWeight = 0
	for _, entry in lootTable do totalWeight += entry.Weight end
	local roll = math.random(1, totalWeight)
	local cumulative = 0
	for _, entry in lootTable do
		cumulative += entry.Weight
		if roll <= cumulative then return entry.DefId end
	end
	return lootTable[1].DefId
end

local HATCH_COOLDOWN = 1
local lastHatchTime: { [Player]: number } = {}

local function isOnCooldown(player: Player): boolean
	local last = lastHatchTime[player]
	if not last then return false end
	return (tick() - last) < HATCH_COOLDOWN
end

function EggService.Hatch(player: Player, eggId: string)
	print(("[EggService.Hatch] %s | clicked hatch eggId=%s"):format(player.Name, tostring(eggId)))
	local egg = eggRegistry[eggId]
	if not egg then
		print(("[EggService.Hatch] %s | FAIL Unknown egg"):format(player.Name))
		return nil, "Unknown egg"
	end
	if isOnCooldown(player) then
		print(("[EggService.Hatch] %s | FAIL Cooldown"):format(player.Name))
		return nil, "Cooldown"
	end

	local profile = DataManager.GetProfile(player)
	if not profile then
		print(("[EggService.Hatch] %s | FAIL No profile"):format(player.Name))
		return nil, "No profile"
	end

	local petCount = 0
	for _ in profile.Data.Pets do petCount += 1 end
	print(("[EggService.Hatch] %s | petCount=%d/%d | realCoins=%d eggCost=%d"):format(player.Name, petCount, PetConfig.MAX_PETS, profile.Data.Coins, egg.Cost))
	if petCount >= PetConfig.MAX_PETS then
		print(("[EggService.Hatch] %s | FAIL Inventory full"):format(player.Name))
		return nil, "Inventory full"
	end

	if profile.Data.Coins < egg.Cost then
		print(("[EggService.Hatch] %s | FAIL Not enough coins (have=%d need=%d)"):format(player.Name, profile.Data.Coins, egg.Cost))
		return nil, "Not enough coins"
	end
	if egg.Cost > 0 then
		local newBalance = CoinService.Spend(player, egg.Cost, "EggHatch")
		if not newBalance then
			return nil, "Not enough coins"
		end
	end

	lastHatchTime[player] = tick()

	local defId = rollLootTable(egg.LootTable)
	if not defId then return nil, "Empty loot table" end

	local petUID = PetService.AddPet(player, defId)
	if not petUID then
		if egg.Cost > 0 then
			CoinService.Add(player, egg.Cost, "EggRefund", true)
		end
		return nil, "Failed to add pet"
	end

	local petData = profile.Data.Pets[petUID]
	print("[EggService] Hatched!", player.Name, defId, petUID)
	return { PetUID = petUID, DefId = defId, Multiplier = petData.Multiplier, Rarity = petData.Rarity }
end

function EggService.GetEggInfo(eggId: string)
	return eggRegistry[eggId]
end

function EggService.Init()
	-- Register any eggs already tagged
	for _, obj in CollectionService:GetTagged("Egg") do
		registerEgg(obj)
	end
	-- Auto-register eggs that appear later (e.g. map load)
	CollectionService:GetInstanceAddedSignal("Egg"):Connect(registerEgg)
	CollectionService:GetInstanceRemovedSignal("Egg"):Connect(unregisterEgg)

	EventHub.EggRemote.OnServerEvent:Connect(function(player, action, ...)
		if typeof(action) ~= "string" then return end

		if action == "hatch" then
			local eggId = ...
			if typeof(eggId) ~= "string" then return end
			local result, err = EggService.Hatch(player, eggId)
			if result then
				local pets, equipped = PetService.GetPets(player)
				EventHub.EggRemote:FireClient(player, "hatchResult", result)
				EventHub.PetRemote:FireClient(player, "sync", pets, equipped)
			else
				EventHub.EggRemote:FireClient(player, "hatchFail", err)
			end

		elseif action == "getEggInfo" then
			local eggId = ...
			if typeof(eggId) ~= "string" then return end
			EventHub.EggRemote:FireClient(player, "eggInfo", eggId, EggService.GetEggInfo(eggId))
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastHatchTime[player] = nil
	end)
end

return EggService