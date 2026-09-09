local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local EventHub         = require(ReplicatedStorage:WaitForChild("EventHub"))
local showLandingScore = EventHub.showLandingScore
local player           = Players.LocalPlayer

local lastScoreWasPerfect = false
local currentState        = player:GetAttribute("PlayerState")

local cachedTrophyModel = nil
local function getTrophyModel()
	if cachedTrophyModel and cachedTrophyModel.Parent then
		return cachedTrophyModel
	end
	local activeMap = Workspace:FindFirstChild("__ActiveMap")
	if not activeMap then return nil end
	local podium = activeMap:FindFirstChild("Podium")
	if not podium then return nil end
	local trophyModel = podium:FindFirstChild("Trophy")
	if not trophyModel then return nil end
	cachedTrophyModel = trophyModel
	return trophyModel
end

local function setTrophyTransparency(value)
	local model = getTrophyModel()
	if not model then
		return
	end
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Transparency = value
		end
	end
end

local function refreshTrophy()
	if currentState == "Landed" and lastScoreWasPerfect then
		setTrophyTransparency(1)
	else
		setTrophyTransparency(0)
	end
end

showLandingScore.Event:Connect(function(score, _label, _color)
	lastScoreWasPerfect = (score == 100)
	refreshTrophy()
end)

player:GetAttributeChangedSignal("PlayerState"):Connect(function()
	local newState = player:GetAttribute("PlayerState")

	if currentState == "Landed" and newState ~= "Landed" then
		lastScoreWasPerfect = false
	end

	currentState = newState
	refreshTrophy()
end)
