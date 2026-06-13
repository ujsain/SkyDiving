--[[
	LoadingHandler (ReplicatedFirst)
	Shows a loading screen while the map + assets load.
	Flow:
		1. Remove default Roblox loading screen
		2. Show custom loading screen
		3. Wait for __ActiveMap to appear in Workspace (server replication)
		4. Preload assets (meshes, textures, sounds) with progress bar
		5. Fade out loading screen
]]

local ContentProvider   = game:GetService("ContentProvider")
local Players           = game:GetService("Players")
local ReplicatedFirst   = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")

local EventHub  = require(ReplicatedStorage:WaitForChild("EventHub"))

-- Listen for server confirmation that we're staying in this place.
-- Set up early so we don't miss the fire if ProfileReady is fast.
local stayHere = false
EventHub.StayHere.OnClientEvent:Connect(function()
	stayHere = true
end)

-- Remove Roblox default loading screen
ReplicatedFirst:RemoveDefaultLoadingScreen()

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Clone our loading screen into PlayerGui so it renders
local loadingGui = ReplicatedFirst:WaitForChild("LoadingScreen"):Clone()
loadingGui.Parent = playerGui

local bg        = loadingGui:WaitForChild("Background")
local container = bg:WaitForChild("Container")
local status    = container:WaitForChild("Status")
local barTrack  = container:WaitForChild("BarTrack")
local barFill   = barTrack:WaitForChild("BarFill")
local pct       = container:WaitForChild("Percentage")

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function setProgress(fraction, text)
	fraction = math.clamp(fraction, 0, 1)
	barFill.Size = UDim2.new(fraction, 0, 1, 0)
	pct.Text = math.floor(fraction * 100) .. "%"
	if text then
		status.Text = text
	end
end

local function fadeOut()
	status.Text = "Ready!"
	pct.Text = "100%"
	barFill.Size = UDim2.new(1, 0, 1, 0)

	task.wait(0.5)

	local tween = TweenService:Create(
		bg,
		TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	)

	-- Fade all text + bar
	for _, desc in ipairs(container:GetDescendants()) do
		if desc:IsA("TextLabel") then
			TweenService:Create(desc, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
		elseif desc:IsA("Frame") then
			TweenService:Create(desc, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		end
	end

	tween:Play()
	tween.Completed:Wait()

	loadingGui:Destroy()
end

---------------------------------------------------------------------------
-- Loading sequence
---------------------------------------------------------------------------

-- Phase 1: Wait for map to replicate from server
local MINIMUM_DISPLAY_TIME = 0.1
local loadStartTime = tick()

setProgress(0, "Waiting for map...")

local mapRoot = workspace:WaitForChild("__ActiveMap", 30)

if not mapRoot then
	setProgress(1, "Map load timed out — entering game")
	task.wait(1)
	fadeOut()
	return
end

-- Phase 2: Preload assets
setProgress(0.1, "Loading assets...")

local descendants = mapRoot:GetDescendants()
local total = #descendants
local loaded = 0

-- Preload with progress callback
ContentProvider:PreloadAsync(descendants, function(assetId, assetFetchStatus)
	loaded += 1
	local fraction = 0.1 + (loaded / total) * 0.80
	setProgress(fraction, "Loading assets... (" .. loaded .. "/" .. total .. ")")
end)

setProgress(0.92, "Preparing world...")

-- Ensure the screen shows for at least MINIMUM_DISPLAY_TIME
local elapsed = tick() - loadStartTime
if elapsed < MINIMUM_DISPLAY_TIME then
	local remaining = MINIMUM_DISPLAY_TIME - elapsed
	local tweenFill = TweenService:Create(
		barFill,
		TweenInfo.new(remaining, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.new(1, 0, 1, 0) }
	)
	tweenFill:Play()
	task.wait(remaining)
end

-- Phase 3: Wait for server to confirm we're staying before revealing the map
setProgress(1, "Ready!")
if not stayHere then
	status.Text = "Entering world..."
	EventHub.StayHere.OnClientEvent:Wait()
end
fadeOut()
