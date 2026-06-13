--[[
	RespawnAfterLanding
	Handles teleporting the player back to SpawnLocation when they
	touch the TeleportPoint in the map. Also cancels if a new fall starts.
	Uses the shared ScreenFade module.
]]

local Players      = game:GetService("Players")
local Workspace    = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local ScreenFade = require(script.Parent:WaitForChild("ScreenFade"))
local MapConfig  = require(game.ReplicatedStorage:WaitForChild("Config"):WaitForChild("MapConfig"))

local player = Players.LocalPlayer

local EventHub             = require(game.ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedFalling = EventHub.playerStartedFalling
local stateRemote          = EventHub.PlayerStateChanged

-- Config
local CAMERA_DISTANCE   = 14
local CAMERA_HEIGHT     = 2.1
local CAMERA_TWEEN_TIME = 0.6

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function getSpawnCFrame()
	return MapConfig.getSpawnCFrame()
end

---------------------------------------------------------------------------
-- Camera framing
---------------------------------------------------------------------------
local function playRespawnCameraSequence(character)
	local hrp      = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid then return end

	local camera = Workspace.CurrentCamera
	local look   = hrp.CFrame.LookVector
	local focus  = hrp.Position + Vector3.new(0, 1, 0)

	local backPos    = focus - look * CAMERA_DISTANCE + Vector3.new(0, CAMERA_HEIGHT, 0)
	local backCFrame = CFrame.lookAt(backPos, focus)

	camera.CameraType = Enum.CameraType.Scriptable

	local tween = TweenService:Create(
		camera,
		TweenInfo.new(CAMERA_TWEEN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = backCFrame }
	)
	tween:Play()
	tween.Completed:Wait()

	camera.CameraSubject = humanoid
	camera.CameraType    = Enum.CameraType.Custom
end

---------------------------------------------------------------------------
-- TeleportPoint touch handler
---------------------------------------------------------------------------
local isTeleporting = false
local touchConnections = {}

local function doTeleport()
	if isTeleporting then return end
	isTeleporting = true

	local ok, err = pcall(function()
		local character = player.Character
		if not character then return end
		local hrp = character:FindFirstChild("HumanoidRootPart")
		if not hrp then return end

		-- Fade to black
		ScreenFade:FadeIn()

		-- Re-check after yield — character may have been destroyed during fade
		character = player.Character
		if not character then ScreenFade:SetClear() return end
		hrp = character:FindFirstChild("HumanoidRootPart")
		if not hrp then ScreenFade:SetClear() return end

		-- Teleport to spawn
		hrp.CFrame = getSpawnCFrame()

		-- Set state back to Idle so arrow hides and systems reset
		stateRemote:FireServer("Idle")

		task.wait(0.3)

		-- Fade back in
		ScreenFade:FadeOut()

		-- Smooth camera
		playRespawnCameraSequence(character)
	end)

	if not ok then
		warn("[TeleportPoint] doTeleport error: " .. tostring(err))
		ScreenFade:SetClear()
	end

	isTeleporting = false
end

local function isLocalPlayerPart(hit)
	local character = player.Character
	if not character then return false end
	return hit:IsDescendantOf(character)
end

local function connectTeleportPoint(folder)
	for _, desc in ipairs(folder:GetDescendants()) do
		if desc:IsA("BasePart") then
			local conn = desc.Touched:Connect(function(hit)
				if isLocalPlayerPart(hit) then
					doTeleport()
				end
			end)
			table.insert(touchConnections, conn)
		end
	end
end

local function clearConnections()
	for _, conn in ipairs(touchConnections) do
		conn:Disconnect()
	end
	touchConnections = {}
end

-- Find and connect to TeleportPoint in the map
local function setupTeleportPoint()
	clearConnections()

	-- Try __ActiveMap first, then fall back to any Map folder in workspace
	local mapRoot = MapConfig.getMapRoot()
	if not mapRoot then
		for _, child in ipairs(Workspace:GetChildren()) do
			if child.Name:find("Map") and (child:IsA("Folder") or child:IsA("Model")) then
				mapRoot = child
				break
			end
		end
	end 
	
	if not mapRoot then
		warn("[TeleportPoint] No map root found")
		return
	end

	local tpFolder = mapRoot:FindFirstChild("TeleportPoint", true)
	if not tpFolder then return end

	-- Find ALL Detector parts across all TeleportPoint children
	local detectorCount = 0
	for _, desc in ipairs(tpFolder:GetDescendants()) do
		if desc.Name == "Detector" and desc:IsA("BasePart") then
			detectorCount += 1
			local conn = desc.Touched:Connect(function(hit)
				if isLocalPlayerPart(hit) then
					doTeleport()
				end
			end)
			table.insert(touchConnections, conn)
		end
	end

	if detectorCount == 0 then
		connectTeleportPoint(tpFolder)
	end
end

---------------------------------------------------------------------------
-- Event wiring
---------------------------------------------------------------------------

-- Cancel teleport if player starts a new fall mid-fade
playerStartedFalling.Event:Connect(function()
	if isTeleporting then
		isTeleporting = false
		ScreenFade:SetClear()

		local camera = Workspace.CurrentCamera
		if camera.CameraType == Enum.CameraType.Scriptable then
			local character = player.Character
			local humanoid  = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
			camera.CameraType = Enum.CameraType.Custom
		end
	end
end)

-- Re-setup when map changes
local mapChangedEvt = EventHub.MapConfigChanged
if mapChangedEvt then
	mapChangedEvt.Event:Connect(function()
		task.wait(1) -- let map load
		setupTeleportPoint()
	end)
end

-- Initial setup (delayed to let map load)
task.spawn(function()
	task.wait(2)
	setupTeleportPoint()
end)
