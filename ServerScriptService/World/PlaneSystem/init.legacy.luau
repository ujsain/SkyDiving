--[[
	PlaneSystem  (central orchestrator)
	ONE script that manages ALL planes tagged "CutscenePlane".
	Each tagged plane gets its own countdown timer + cutscene runner.
	To add a new plane: just tag the model "CutscenePlane" in Studio.

	Hierarchy:
	  ServerScriptService
	   +-- PlaneSystem (this script)
	       +-- CountdownTimer  (ModuleScript, class)
	       +-- CutsceneRunner   (ModuleScript, class)
]]

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CountdownTimer = require(script:WaitForChild("CountdownTimer"))
local CutsceneRunner = require(script:WaitForChild("CutsceneRunner"))
local PlaneConfig    = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))
local PlaneUnlockService = require(game.ServerScriptService.Data.PlaneUnlockService)

-- Shared constants
local TAG = PlaneConfig.TAG
local ATTR_NAME = PlaneConfig.COUNTDOWN_ATTR
local STATE_ATTR = PlaneConfig.PLANE_STATE_ATTR

---------------------------------------------------------------------------
-- 3D Billboard countdown (replaces the old 2D ScreenGui HUD)
---------------------------------------------------------------------------
local function colorFor(text)
	if text == "GO!" then
		return Color3.fromRGB(100, 255, 100)
	end
	local n = tonumber(text)
	if not n then
		return Color3.fromRGB(255, 255, 255)
	end
	if n > 3 then
		return Color3.fromRGB(255, 255, 255)
	elseif n > 1 then
		return Color3.fromRGB(255, 200, 50)
	end
	return Color3.fromRGB(255, 60, 60)
end

local function createBillboard(planeModel, adornee)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "CountdownBillboard"
	billboard.Adornee = adornee
	billboard.Size = UDim2.new(12, 0, 6, 0)
	billboard.StudsOffset = Vector3.new(0, 10, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 150
	billboard.Parent = adornee

	local label = Instance.new("TextLabel")
	label.Name = "CountdownLabel"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.3
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.Parent = billboard

	local function update()
		local text = planeModel:GetAttribute(ATTR_NAME)
		if type(text) == "string" and text ~= "" then
			label.Text = text
			label.TextColor3 = colorFor(text)
			billboard.Enabled = true
		else
			billboard.Enabled = false
		end
	end

	planeModel:GetAttributeChangedSignal(ATTR_NAME):Connect(update)
	update()

	return billboard
end

-- Per-plane config readers. Each plane Model should have a Configuration
-- child with NumberValue children ("TriggerRange", "CountdownSeconds").
-- If the Configuration or a value is missing, the PlaneConfig default is used.
local function getConfigValue(planeModel, name, default)
	local config = planeModel:FindFirstChild("Configuration")
	if not config then return default end
	local val = config:FindFirstChild(name)
	if not val or not val:IsA("NumberValue") then return default end
	return val.Value
end

local function getTriggerRange(planeModel)
	local v = getConfigValue(planeModel, "TriggerRange", PlaneConfig.TRIGGER_RANGE)
	return (v > 0) and v or PlaneConfig.TRIGGER_RANGE
end

local function getCountdownSeconds(planeModel)
	local v = getConfigValue(planeModel, "CountdownSeconds", PlaneConfig.COUNTDOWN_SECONDS)
	return (v >= 1) and math.floor(v) or PlaneConfig.COUNTDOWN_SECONDS
end

local function getPlanePrice(planeModel)
	local priceObj = planeModel:FindFirstChild("PlanePrice")
	if priceObj and priceObj:IsA("IntValue") then
		return priceObj.Value
	end
	return 0
end

---------------------------------------------------------------------------
-- Shared RemoteEvent (one for all planes) — now from EventHub
---------------------------------------------------------------------------
local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local fadeRemote = EventHub.CutsceneFade

---------------------------------------------------------------------------
-- Per-plane state table
---------------------------------------------------------------------------
local planeStates = {} -- keyed by plane Model instance

---------------------------------------------------------------------------
-- Helper: get all players within range of a position
---------------------------------------------------------------------------
local function getNearbyPlayers(position, range)
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if hrp and (hrp.Position - position).Magnitude <= range then
			table.insert(list, player)
		end
	end
	return list
end

---------------------------------------------------------------------------
-- Scale a RangeCircle + its torus Mesh to match the given diameter.
-- Hides the cylinder Part and sets all effects to idle (disabled).
---------------------------------------------------------------------------
local BASE_DIAMETER = 100  -- authored mesh size in Studio

local function initRangeCircle(planeModel)
	local range  = getTriggerRange(planeModel)
	local circle = planeModel:FindFirstChild("RangeCircle")
	if not circle or not circle:IsA("BasePart") then return end

	local diameter = range * 2
	circle.Size = Vector3.new(0.2, diameter, diameter)

	local mesh = circle:FindFirstChild("Mesh")
	if not mesh or not mesh:IsA("MeshPart") then return end

	-- Hide the cylinder Part; the torus Mesh is the visual
	circle.Transparency = 1

	-- Scale the torus ring to match trigger range
	local scale = diameter / BASE_DIAMETER
	mesh.Size = Vector3.new(diameter, 0.3 * scale, diameter)
	mesh.Transparency = 0.65 -- idle opacity

	-- Disable all effects until player enters range (client toggles them)
	for _, child in ipairs(mesh:GetChildren()) do
		if child:IsA("ParticleEmitter") or child:IsA("PointLight") then
			child.Enabled = false
		end
	end
end

---------------------------------------------------------------------------
-- Setup: called once per tagged plane
---------------------------------------------------------------------------
local ServerStorage = game:GetService("ServerStorage")

local function setupPlane(planeModel)
	if planeStates[planeModel] then return end

	-- Skip planes still sitting in ServerStorage; only register the
	-- clones that MapService moves into Workspace.
	if planeModel:IsDescendantOf(ServerStorage) then return end

	local engine = planeModel:FindFirstChild("Core", true)

	-- Collect ALL parts named "SpawnPosition" so designers can place
	-- 1 or many.  When there are several, the runner picks one at random.
	local spawnParts = {}
	for _, desc in ipairs(planeModel:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name == "SpawnPosition" then
			table.insert(spawnParts, desc)
		end
	end

	if not engine or #spawnParts == 0 then
		warn("[PlaneSystem] Plane '" .. planeModel:GetFullName() .. "' missing Core or SpawnPosition(s), skipping.")
		return
	end
	
	-- Each plane uses its own SpawnPosition(s) as-is. Set the Y in Studio
	-- to control how high the player spawns for that specific plane.
	-- If multiple SpawnPositions exist, one is chosen at random per cutscene.

	-- Snapshot parked position
	local originCFrame = planeModel:GetPivot()

	-- Anchor all parts for rigid PivotTo
	for _, d in ipairs(planeModel:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end

	-- Create per-plane instances
	local countdown = getCountdownSeconds(planeModel)
	local timer  = CountdownTimer.new(planeModel, countdown)
	local runner = CutsceneRunner.new(planeModel, spawnParts, originCFrame, fadeRemote)

	-- 3D world billboard above the plane
	createBillboard(planeModel, engine)

	initRangeCircle(planeModel)

	-- Wire countdown finish -> cutscene
	timer:onFinished(function()
		local range = getTriggerRange(planeModel)
		local allNearby = getNearbyPlayers(engine.Position, range)
		-- Only unlocked players board the plane.
		local passengers = {}
		local pName = planeModel.Name
		local pPrice = getPlanePrice(planeModel)
		for _, p in ipairs(allNearby) do
			if PlaneUnlockService.isUnlocked(p, pName, pPrice) then
				table.insert(passengers, p)
			end
		end
		if #passengers > 0 then
			task.spawn(function()
				planeModel:SetAttribute(STATE_ATTR, "InAir")
				runner:run(passengers)
				-- Plane is back and parked; show the default countdown again.
				planeModel:SetAttribute(STATE_ATTR, "Idle")
				timer:resetDisplay()
			end)
		else
			-- No passengers left; restore billboard immediately.
			planeModel:SetAttribute(STATE_ATTR, "Idle")
			timer:resetDisplay()
		end
	end)

	-- Initial plane state
	planeModel:SetAttribute(STATE_ATTR, "Idle")

	local price = getPlanePrice(planeModel)

	planeStates[planeModel] = {
		plane  = planeModel,
		engine = engine,
		timer  = timer,
		runner = runner,
		price  = price,
		_lockedNearby = {},     -- tracks locked players in range for attribute cleanup
		_boardingPlayers = {},  -- tracks players we moved into "Boarding" so we can release them
	}

	print("[PlaneSystem] Registered plane: " .. planeModel:GetFullName())
end

---------------------------------------------------------------------------
-- Teardown: called when a tagged plane is removed
---------------------------------------------------------------------------
local function teardownPlane(planeModel)
	planeStates[planeModel] = nil
end

---------------------------------------------------------------------------
-- Register existing planes + listen for future ones
---------------------------------------------------------------------------
for _, plane in ipairs(CollectionService:GetTagged(TAG)) do
	setupPlane(plane)
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(setupPlane)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(teardownPlane)

---------------------------------------------------------------------------
-- Main loop: check ALL planes every frame
---------------------------------------------------------------------------
RunService.Heartbeat:Connect(function()
	for _, state in pairs(planeStates) do
		if state.runner:isBusy() then
			-- Clear lock attributes for everyone while plane is in the air.
			for player, _ in pairs(state._lockedNearby) do
				player:SetAttribute("NearLockedPlane", nil)
				player:SetAttribute("NearLockedPlanePrice", nil)
			end
			state._lockedNearby = {}
			continue
		end

		local range   = getTriggerRange(state.plane)
		local nearby  = getNearbyPlayers(state.engine.Position, range)
		local pName   = state.plane.Name
		local pPrice  = state.price

		-- Split nearby into eligible (unlocked) and locked.
		local eligible = {}
		local newLockedSet = {}
		for _, p in ipairs(nearby) do
			if PlaneUnlockService.isUnlocked(p, pName, pPrice) then
				table.insert(eligible, p)
			else
				newLockedSet[p] = true
			end
		end

		-- Notify locked players entering range.
		for player, _ in pairs(newLockedSet) do
			if not state._lockedNearby[player] then
				player:SetAttribute("NearLockedPlane", pName)
				player:SetAttribute("NearLockedPlanePrice", pPrice)
			end
		end

		-- Clear attributes for locked players who left range.
		for player, _ in pairs(state._lockedNearby) do
			if not newLockedSet[player] then
				player:SetAttribute("NearLockedPlane", nil)
				player:SetAttribute("NearLockedPlanePrice", nil)
			end
		end

		state._lockedNearby = newLockedSet

		-- Build a quick lookup of who is eligible & in range this frame.
		local eligibleSet = {}
		for _, p in ipairs(eligible) do
			eligibleSet[p] = true
		end

		-- Release anyone we previously moved into "Boarding" who has now left
		-- range. Without this the player's PlayerState stays "Boarding" forever,
		-- so the Skydive tutorial's "Hold on — you're about to jump!" panel
		-- (activeOn = Boarding) never goes away. Only ever flip Boarding -> Idle
		-- so we never stomp a player who already advanced (Cutscene, Skydiving,
		-- ...). This loop also self-cleans the set as states move on.
		for p, _ in pairs(state._boardingPlayers) do
			if not eligibleSet[p] then
				if p.Parent and p:GetAttribute("PlayerState") == "Boarding" then
					p:SetAttribute("PlayerState", "Idle")
				end
				state._boardingPlayers[p] = nil
			elseif p:GetAttribute("PlayerState") ~= "Boarding" then
				-- Advanced past boarding (e.g. the cutscene started) -- stop tracking.
				state._boardingPlayers[p] = nil
			end
		end

		-- Promote any eligible player who is still Idle into "Boarding" -- even
		-- if the countdown is ALREADY running because someone else started it.
		-- Each player must pass through Boarding so their own (per-player, client
		-- side) tutorial advances goToPlane -> board. A late joiner who skipped
		-- straight to the cutscene would get stuck on goToPlane (state never hit
		-- "Boarding") with its panel hidden once they leave the Idle state.
		for _, p in ipairs(eligible) do
			if p:GetAttribute("PlayerState") == "Idle" then
				p:SetAttribute("PlayerState", "Boarding")
				state._boardingPlayers[p] = true
			end
		end

		-- Drive the shared countdown + plane billboard state.
		if state.timer:isRunning() then
			-- Cancel only if EVERY eligible player has left range.
			if #eligible == 0 then
				state.timer:cancel()
				state.plane:SetAttribute(STATE_ATTR, "Idle")
			end
		elseif #eligible > 0 then
			state.plane:SetAttribute(STATE_ATTR, "Boarding")
			local countdown = getCountdownSeconds(state.plane)
			state.timer:start(countdown)
		end
	end
end)