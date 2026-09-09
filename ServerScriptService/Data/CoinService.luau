local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local Players            = game:GetService("Players")

local DataManager = require(ServerScriptService.Data.DataManager)
local CoinConfig  = require(ReplicatedStorage.Coins.CoinConfig)
local GliderConfig = require(ReplicatedStorage.Config.GliderConfig)
local MultiplierService = require(ServerScriptService.Data.PetSystem.MultiplierService)
local JumpTracker = require(ServerScriptService.Analytics.JumpTrackerService)
local EventHub    = require(ReplicatedStorage.EventHub)

local CoinService = {}

local MAX_COINS = CoinConfig.MAX_COINS

local function getProfile(player: Player)
	return DataManager.GetProfile(player)
end

function CoinService.GetBalance(player: Player): number
	local profile = getProfile(player)
	if not profile then return 0 end
	return profile.Data.Coins
end

local function addCoins(player: Player, amount: number): number?
	local profile = getProfile(player)
	if not profile then return nil end

	if typeof(amount) ~= "number" then return nil end
	if amount ~= amount then return nil end
	if amount <= 0 then return nil end
	if amount ~= math.floor(amount) then return nil end

	local newBalance = math.min(profile.Data.Coins + amount, MAX_COINS)
	profile.Data.Coins = newBalance
	player:SetAttribute("Coins", newBalance)
	return newBalance
end

local function removeCoins(player: Player, amount: number): number?
	local profile = getProfile(player)
	if not profile then return nil end

	if typeof(amount) ~= "number" then return nil end
	if amount ~= amount then return nil end
	if amount <= 0 then return nil end
	if amount ~= math.floor(amount) then return nil end

	if profile.Data.Coins < amount then return nil end

	local newBalance = profile.Data.Coins - amount
	profile.Data.Coins = newBalance
	player:SetAttribute("Coins", newBalance)
	return newBalance
end

local RATE_LIMITS: { [string]: number } = {
	RingPass = 0.01,
}

local lastAwardTime: { [any]: { [string]: number } } = {}

local function isRateLimited(player: Player, reason: string): boolean
	local limit = RATE_LIMITS[reason]
	if not limit then return false end
	local playerTimes = lastAwardTime[player]
	if not playerTimes then return false end
	local last = playerTimes[reason]
	if not last then return false end
	return (tick() - last) < limit
end

local function stampAward(player: Player, reason: string)
	if not lastAwardTime[player] then
		lastAwardTime[player] = {}
	end
	lastAwardTime[player][reason] = tick()
end

function CoinService.Add(player: Player, amount: number, reason: string, silent: boolean?): number?
	print(("[CoinService.Add] %s | amount=%s reason=%s | balanceBefore=%d"):format(player.Name, tostring(amount), tostring(reason), CoinService.GetBalance(player)))
	if isRateLimited(player, reason) then
		print(("[CoinService.Add] %s | REJECTED rate-limited (reason=%s)"):format(player.Name, tostring(reason)))
		return nil
	end

	local newBalance = addCoins(player, amount)
	if not newBalance then
		print(("[CoinService.Add] %s | REJECTED by addCoins (invalid amount/no profile)"):format(player.Name))
		return nil
	end
	print(("[CoinService.Add] %s | OK newBalance=%d"):format(player.Name, newBalance))

	stampAward(player, reason)
	JumpTracker.OnCoinEvent(player, amount, reason)
	if not silent then
		EventHub.CoinRemote:FireClient(player, amount, reason, newBalance)
	end
	return newBalance
end

function CoinService.Spend(player: Player, amount: number, reason: string): number?
	print(("[CoinService.Spend] %s | amount=%s reason=%s | balanceBefore=%d"):format(player.Name, tostring(amount), tostring(reason), CoinService.GetBalance(player)))
	local newBalance = removeCoins(player, amount)
	if not newBalance then
		print(("[CoinService.Spend] %s | REJECTED not enough / invalid (have=%d, need=%s)"):format(player.Name, CoinService.GetBalance(player), tostring(amount)))
		return nil
	end
	print(("[CoinService.Spend] %s | OK newBalance=%d"):format(player.Name, newBalance))
	JumpTracker.OnCoinEvent(player, -amount, reason)

	EventHub.CoinRemote:FireClient(player, -amount, reason, newBalance)
	return newBalance
end

function CoinService.Init()
	EventHub.CoinRemote.OnServerEvent:Connect(function(player, action, ...)
		if typeof(action) ~= "string" then return end

		if action == "spend" then
			local amount, itemId = ...
			if typeof(amount) ~= "number" then return end
			if typeof(itemId) ~= "string" then return end
			CoinService.Spend(player, amount, itemId)

		elseif action == "RingPass" then
			if not player:GetAttribute("Tutorial_Skydive_Done") then return end
			local glider = player:GetAttribute("CurrentGlider") or "Umbrella"
			local petMult = MultiplierService.GetMultiplier(player)
			local amount = math.floor(CoinConfig.RingPass * GliderConfig.GetMultiplier(glider) * petMult)
			CoinService.Add(player, amount, "RingPass", true)

		elseif action == "LandingBonus" then
			local score = ...
			if typeof(score) ~= "number" then return end

			local glider = player:GetAttribute("CurrentGlider") or "Umbrella"
			local petMult = MultiplierService.GetMultiplier(player)
			local ringValue = CoinConfig.RingPass * GliderConfig.GetMultiplier(glider)
			local bonus = math.floor(score * ringValue / 10 * petMult)
			if bonus <= 0 then return end
			CoinService.Add(player, bonus, "LandingBonus", true)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastAwardTime[player] = nil
	end)
end

return CoinService
