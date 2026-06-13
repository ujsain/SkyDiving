-- LandingScoreClient
-- Glue layer. When the player lands, raycasts down to detect which
-- Podium tier they hit, then fires the UI signal with score/label/color.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LandingScoring          = require(script.LandingScoring)
local LandingCoinsMultiplier  = require(script.LandingCoinsMultiplier)

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local playerLanded     = EventHub.playerLanded
local showLandingScore = EventHub.showLandingScore

local player = Players.LocalPlayer

playerLanded.Event:Connect(function(reason)
	if reason == "SkipButtonClicked" then return end

	local character = player.Character
	if not character then return end

	local tier = LandingScoring.detectLanding(character)
	LandingCoinsMultiplier.award(tier.score)
	showLandingScore:Fire(tier.score, tier.label, tier.color)

	-- Broadcast to server so all players see the 3D score billboard
	EventHub.BroadcastScore:FireServer(tier.score, tier.label, {tier.color.R, tier.color.G, tier.color.B})
end)
