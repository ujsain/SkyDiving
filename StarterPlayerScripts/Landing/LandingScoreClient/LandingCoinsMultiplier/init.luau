--[[
	LandingCoinsMultiplier
	On landing, awards bonus = (landingScore × ringCoinValue) / 10.
]]

local Players          = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinController = require(ReplicatedStorage:WaitForChild("Coins"):WaitForChild("CoinController"))
local CoinConfig     = require(ReplicatedStorage:WaitForChild("Coins"):WaitForChild("CoinConfig"))
local GliderConfig   = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GliderConfig"))
local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local LandingBonusEffect = require(script:WaitForChild("LandingBonusEffect"))

local player = Players.LocalPlayer

local LandingCoinsMultiplier = {}

local function getRingCoinValue(): number
	local glider = player:GetAttribute("CurrentGlider") or "Umbrella"
	local petMult = player:GetAttribute("PetMultiplier") or 1
	local base = CoinConfig.RingPass or 10
	return base * GliderConfig.GetMultiplier(glider) * petMult
end

function LandingCoinsMultiplier.award(landingScore: number): number
	if landingScore <= 0 then return 0 end

	local bonus = math.floor(landingScore * getRingCoinValue() / 10)
	if bonus <= 0 then return 0 end

	CoinController.PredictAdd(bonus, "LandingBonus")
	EventHub.CoinRemote:FireServer("LandingBonus", landingScore)

	LandingBonusEffect.play(bonus, landingScore)

	return bonus
end

return LandingCoinsMultiplier
