local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local EventHub    = require(ReplicatedStorage:WaitForChild("EventHub"))
local PlaneConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))
local MapConfig   = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("MapConfig"))

local Shared       = script.Parent.Parent:WaitForChild("Shared")
local PanelView    = require(Shared:WaitForChild("PanelView"))
local Beam         = require(Shared:WaitForChild("Beam"))
local CameraRotator = require(script:WaitForChild("CameraRotator"))

local Skydive = {
	id    = "Skydive",
	order = 1,
	steps = { "goToPlane", "board", "cutscene", "skydiving", "gliding", "land" },
}

local STEPS = {
	{
		id = "goToPlane",
		msg = "\u{2708}\u{FE0F} Head to the plane and board when ready!",
		panel = "bottom",
		arrow = "plane",
		activeState = "Idle",
		planeAvailable = true,
		completeState = "Boarding",
	},
	{
		id = "board",
		msg = "\u{1FA82} Hold on \u{2014} you're about to jump!",
		panel = "bottom",
		activeState = "Boarding",
		completeState = "Cutscene",
	},
	{
		id = "cutscene",
		msg = "\u{1FA82} Hold on \u{2014} get ready to jump!",
		panel = "bottom",
		activeState = "Cutscene",
		completeState = "Skydiving",
	},
	{
		id = "skydiving",
		msg = "You're skydiving! Steer toward the target.",
		panel = "right",
		activeState = "Skydiving",
		completeState = "Gliding",
	},
	{
		id = "gliding",
		msg = "\u{1F32C}\u{FE0F} Glider deployed! Aim for the landing zone.",
		panel = "bottom",
		activeState = "Gliding",
		completeState = "Landed",
	},
	{
		id = "land",
		msg    = "\u{1F3AF} Great landing! Follow the beam to teleport.",
		msgBad = "\u{1F605} Bad landing! No worries, you can try again \u{2014} follow the beam to teleport.",
		panel = "bottom",
		arrow = "teleport",
		activeState = "Landed",
		completeLeftState = "Landed",
	},
}

local function stepById(id)
	for _, s in ipairs(STEPS) do
		if s.id == id then return s end
	end
	return nil
end

local lastLandingScore: number? = nil

local function playerMissedLanding(): boolean
	return lastLandingScore == 0
end

local function getPlaneModel(): Instance?
	local mapRoot = workspace:FindFirstChild("__ActiveMap")
	if not mapRoot then return nil end
	return mapRoot:FindFirstChild("German Plane", true)
end

local function isPlaneAvailable(): boolean
	local plane = getPlaneModel()
	if not plane then return true end
	return plane:GetAttribute(PlaneConfig.PLANE_STATE_ATTR) ~= "InAir"
end

local function resolvePlaneTarget(isStale)
	local model = getPlaneModel()
	if not model then
		local mapRoot = workspace:FindFirstChild("__ActiveMap")
		if not mapRoot then
			EventHub.MapChanged.OnClientEvent:Wait()
			if isStale() then return nil end
			mapRoot = workspace:WaitForChild("__ActiveMap")
		end
		model = mapRoot:FindFirstChild("Eagle Plane", true)
		if not model then
			local tries = 0
			while not model and not isStale() and tries < 100 do
				task.wait(0.1)
				model = mapRoot:FindFirstChild("Eagle Plane", true)
				tries += 1
			end
		end
	end
	if not model then return nil end
	return model:FindFirstChild("Core", true) or model
end

local function resolveTeleportTarget(): BasePart?
	local mapRoot = MapConfig.getMapRoot()
	if not mapRoot then return nil end
	local tpFolder = mapRoot:FindFirstChild("TeleportPoint", true)
	if not tpFolder then return nil end
	if tpFolder:IsA("BasePart") then return tpFolder end
	for _, desc in ipairs(tpFolder:GetDescendants()) do
		if desc:IsA("BasePart") then return desc end
	end
	return nil
end

function Skydive.run(ctx)
	table.insert(ctx.bin, EventHub.showLandingScore.Event:Connect(function(score)
		lastLandingScore = score
	end))
	table.insert(ctx.bin, EventHub.playerStartedFalling.Event:Connect(function()
		lastLandingScore = nil
	end))

	table.insert(ctx.bin, EventHub.playerStartedFalling.Event:Connect(function()
		if ctx.isStale() then return end
		CameraRotator.start()
	end))
	table.insert(ctx.bin, EventHub.playerStartedGliding.Event:Connect(function()
		CameraRotator.stop()
	end))
	table.insert(ctx.bin, EventHub.playerLanded.Event:Connect(function()
		CameraRotator.stop()
	end))
	table.insert(ctx.bin, function()
		CameraRotator.stop()
	end)

	local startIndex = 1
	while startIndex <= #STEPS and ctx.saved.steps[STEPS[startIndex].id] do
		startIndex += 1
	end
	if startIndex > #STEPS then
		ctx.finish()
		return
	end

	local activateStep
	activateStep = function(index)
		if ctx.isStale() then return end
		local step = STEPS[index]
		if not step then
			PanelView.hide()
			Beam.hide()
			ctx.finish()
			return
		end

		local advanced = false
		local stepConns = {}

		local function disconnectStep()
			for _, c in ipairs(stepConns) do c:Disconnect() end
			table.clear(stepConns)
		end

		local function bindStep(conn)
			table.insert(stepConns, conn)
			table.insert(ctx.bin, conn)
		end

		local function resolveMessage()
			if step.msgBad and playerMissedLanding() then
				return step.msgBad
			end
			return step.msg
		end

		local function showStep()
			if step.msg then
				PanelView.show(step.panel or "bottom", resolveMessage())
			end
			if step.arrow then
				if step.arrow == "plane" then
					task.spawn(function()
						local target = resolvePlaneTarget(ctx.isStale)
						if ctx.isStale() or advanced then return end
						if target then Beam.show(target) end
					end)
				elseif step.arrow == "teleport" then
					local target = resolveTeleportTarget()
					if target then Beam.show(target) end
				end
			end
		end

		local function isActive(): boolean
			if step.planeAvailable and not isPlaneAvailable() then
				return false
			end
			return player:GetAttribute("PlayerState") == step.activeState
		end

		local function evaluateActive()
			if isActive() then
				showStep()
			else
				PanelView.hide()
				Beam.hide()
			end
		end

		local function complete()
			if advanced then return end
			advanced = true
			disconnectStep()
			PanelView.hide()
			Beam.hide()
			ctx.reportStep(step.id)
			activateStep(index + 1)
		end

		bindStep(player:GetAttributeChangedSignal("PlayerState"):Connect(function()
			if ctx.isStale() then return end
			local s = player:GetAttribute("PlayerState")
			evaluateActive()
			if step.completeState and s == step.completeState then
				complete()
			elseif step.completeLeftState and s ~= step.completeLeftState then
				complete()
			end
		end))

		if step.planeAvailable then
			task.spawn(function()
				local plane = getPlaneModel()
				local tries = 0
				while not plane and not ctx.isStale() and not advanced and tries < 20 do
					task.wait(0.5)
					plane = getPlaneModel()
					tries += 1
				end
				if ctx.isStale() or advanced or not plane then return end
				bindStep(plane:GetAttributeChangedSignal(PlaneConfig.PLANE_STATE_ATTR):Connect(function()
					if ctx.isStale() or advanced then return end
					evaluateActive()
				end))
				evaluateActive()
			end)
		end

		evaluateActive()
	end

	activateStep(startIndex)
end

return Skydive
