local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")

local EventHub             = require(ReplicatedStorage:WaitForChild("EventHub"))
local playerLanded         = EventHub.playerLanded
local playerStartedFalling = EventHub.playerStartedFalling

local player = Players.LocalPlayer

local LandingDetector = require(
	script.Parent
		:WaitForChild("LandingScoreClient")
		:WaitForChild("LandingScoring")
		:WaitForChild("LandingDetector")
)

local DULL_FACTOR      = 0.8
local GRAY_TARGET      = Color3.fromRGB(100, 100, 100)
local BLINK_SPEED      = 2
local TRANSPARENCY_A   = 0
local TRANSPARENCY_B   = 0.2
local RESET_DELAY      = 6

local originalColors:    { [BasePart]: Color3 }          = {}
local originalMaterials: { [BasePart]: Enum.Material }   = {}
local originalTransparencies: { [BasePart]: number }     = {}
local blinkConn: RBXScriptConnection? = nil
local isHighlighting = false

local function getPodium(): Folder?
	local mapRoot = workspace:FindFirstChild("__ActiveMap")
	if not mapRoot then return nil end
	return mapRoot:FindFirstChild("Podium")
end

local function getTierParts(): { BasePart }
	local podium = getPodium()
	if not podium then return {} end

	local parts = {}
	for _, child in ipairs(podium:GetChildren()) do
		if child:IsA("BasePart") and child.Name:match("^Tier%d+$") then
			table.insert(parts, child)
		end
	end
	return parts
end

local function detectLandedTier(): BasePart?
	local character = player.Character
	if not character then return nil end

	local hit = LandingDetector.detectBest(character)
	if hit and hit.part:GetAttribute("Score") then
		return hit.part
	end
	return nil
end

local function reset()
	if not isHighlighting then return end
	isHighlighting = false

	if blinkConn then
		blinkConn:Disconnect()
		blinkConn = nil
	end

	for part, col in pairs(originalColors) do
		if part and part.Parent then
			part.Color        = col
			part.Material     = originalMaterials[part] or Enum.Material.SmoothPlastic
			part.Transparency = originalTransparencies[part] or 0
		end
	end
	table.clear(originalColors)
	table.clear(originalMaterials)
	table.clear(originalTransparencies)
end

local function highlightTier(landedPart: BasePart)
	reset()

	local tiers = getTierParts()
	if #tiers == 0 then return end

	isHighlighting = true

	for _, tier in ipairs(tiers) do
		originalColors[tier]         = tier.Color
		originalMaterials[tier]      = tier.Material
		originalTransparencies[tier] = tier.Transparency

		if tier ~= landedPart then
			tier.Color = tier.Color:Lerp(GRAY_TARGET, DULL_FACTOR)
		end
	end

	blinkConn = RunService.Heartbeat:Connect(function()
		if not landedPart or not landedPart.Parent then
			reset()
			return
		end

		local s = math.sin(tick() * BLINK_SPEED * math.pi * 2)
		if s >= 0 then
			landedPart.Material     = Enum.Material.SmoothPlastic
			landedPart.Transparency = TRANSPARENCY_A
		else
			landedPart.Material     = Enum.Material.Neon
			landedPart.Transparency = TRANSPARENCY_B
		end
	end)

	if RESET_DELAY > 0 then
		local currentConn = blinkConn
		task.delay(RESET_DELAY, function()
			if blinkConn == currentConn then
				reset()
			end
		end)
	end
end

playerLanded.Event:Connect(function(reason)
	if reason == "SkipButtonClicked" then return end

	local landedTier = detectLandedTier()
	if landedTier then
		highlightTier(landedTier)
	end
end)

playerStartedFalling.Event:Connect(function()
	reset()
end)
