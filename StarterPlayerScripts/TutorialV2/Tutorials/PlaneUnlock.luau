local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local CollectionService  = game:GetService("CollectionService")

local player = Players.LocalPlayer

local PlaneConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))

local Shared    = script.Parent.Parent:WaitForChild("Shared")
local Beam      = require(Shared:WaitForChild("Beam"))
local PanelView = require(Shared:WaitForChild("PanelView"))

local PlaneUnlock = {
	id    = "PlaneUnlock",
	order = 6,
	steps = { "unlockPlane" },
}

local TARGET_PLANE = "Bomber Plane"
local PANEL_NAME   = "PlaneUnlock"
local HINT_MSG     = "\u{2708}\u{FE0F} You can buy a new plane to reach new heights!"

local function findPlaneModel()
	for _, m in ipairs(CollectionService:GetTagged("CutscenePlane")) do
		if m.Name == TARGET_PLANE and m:IsDescendantOf(workspace) then
			return m
		end
	end
	return nil
end

local function getBomberPrice(): number?
	local model = findPlaneModel()
	if not model then return nil end
	local priceObj = model:FindFirstChild("PlanePrice")
	if priceObj and priceObj:IsA("IntValue") then
		return priceObj.Value
	end
	return nil
end

local function getCoins(): number
	local c = player:GetAttribute("Coins")
	return (typeof(c) == "number") and c or 0
end

local function resolvePlaneTarget(isStale)
	local model = findPlaneModel()
	local tries = 0
	while not model and not isStale() and tries < 50 do
		task.wait(0.1)
		model = findPlaneModel()
		tries += 1
	end
	if not model then return nil end
	if model:IsA("Model") then
		return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true) or model
	end
	return model
end

local function wireHintMirror(ctx)
	local playerGui = player:WaitForChild("PlayerGui")

	local visibleConn
	local hideFn
	local tornDown = false

	local function teardown()
		tornDown = true
		if visibleConn then visibleConn:Disconnect() visibleConn = nil end
		if hideFn then hideFn() end
	end

	task.spawn(function()
		local function waitForChild(parent, name)
			local found = parent:FindFirstChild(name)
			local tries = 0
			while not found and not ctx.isStale() and not tornDown and tries < 200 do
				task.wait(0.1)
				found = parent:FindFirstChild(name)
				tries += 1
			end
			return found
		end

		local planeGui = waitForChild(playerGui, "PlaneUnlockGui")
		if ctx.isStale() or tornDown or not planeGui then return end
		local lockFrame = planeGui:FindFirstChild("LockFrame")
		if not lockFrame then return end

		local function show()
			if tornDown or ctx.isStale() then return end
			PanelView.showNamed(PANEL_NAME, HINT_MSG)
		end
		local function hide()
			PanelView.hideNamed(PANEL_NAME)
		end
		hideFn = hide

		local function reconcile()
			if tornDown or ctx.isStale() then hide() return end
			if planeGui.Enabled and lockFrame.Visible then
				show()
			else
				hide()
			end
		end

		if tornDown then hide() return end

		visibleConn = planeGui:GetPropertyChangedSignal("Enabled"):Connect(reconcile)
		table.insert(ctx.bin, visibleConn)
		local vc2 = lockFrame:GetPropertyChangedSignal("Visible"):Connect(reconcile)
		table.insert(ctx.bin, vc2)
		local origTeardown = teardown
		teardown = function()
			vc2:Disconnect()
			origTeardown()
		end
		table.insert(ctx.bin, function() hide() end)

		hide()
		reconcile()
	end)

	return function() teardown() end
end

function PlaneUnlock.run(ctx)
	if ctx.saved.steps.unlockPlane then
		ctx.finish()
		return
	end

	local advanced = false
	local teardownHint

	local function complete()
		if advanced then return end
		advanced = true
		Beam.hide()
		if teardownHint then teardownHint() end
		ctx.reportStep("unlockPlane")
		ctx.finish()
	end

	if player:GetAttribute("OwnsAnyPlane") == true then
		complete()
		return
	end

	local function isActive(): boolean
		if player:GetAttribute("PlayerState") ~= "Idle" then return false end
		local price = getBomberPrice()
		if price == nil then return false end
		local model = findPlaneModel()
		if model and model:GetAttribute(PlaneConfig.PLANE_STATE_ATTR) == "InAir" then return false end
		return getCoins() >= price
	end

	local function evaluateActive()
		if isActive() then
			task.spawn(function()
				local target = resolvePlaneTarget(ctx.isStale)
				if ctx.isStale() or advanced then return end
				if not isActive() then return end
				if target then Beam.show(target) end
			end)
		else
			Beam.hide()
		end
	end

	table.insert(ctx.bin, player:GetAttributeChangedSignal("OwnsAnyPlane"):Connect(function()
		if ctx.isStale() then return end
		if player:GetAttribute("OwnsAnyPlane") == true then
			complete()
		end
	end))

	table.insert(ctx.bin, player:GetAttributeChangedSignal("PlayerState"):Connect(function()
		if ctx.isStale() or advanced then return end
		evaluateActive()
	end))

	table.insert(ctx.bin, player:GetAttributeChangedSignal("Coins"):Connect(function()
		if ctx.isStale() or advanced then return end
		evaluateActive()
	end))

	table.insert(ctx.bin, CollectionService:GetInstanceRemovedSignal("CutscenePlane"):Connect(function(instance)
		if ctx.isStale() or advanced then return end
		if instance.Name == TARGET_PLANE then
			evaluateActive()
		end
	end))
	table.insert(ctx.bin, CollectionService:GetInstanceAddedSignal("CutscenePlane"):Connect(function(instance)
		if ctx.isStale() or advanced then return end
		if instance.Name == TARGET_PLANE then
			evaluateActive()
		end
	end))

	task.spawn(function()
		local plane = findPlaneModel()
		local tries = 0
		while not plane and not ctx.isStale() and not advanced and tries < 20 do
			task.wait(0.5)
			plane = findPlaneModel()
			tries += 1
		end
		if ctx.isStale() or advanced or not plane then return end
		table.insert(ctx.bin, plane:GetAttributeChangedSignal(PlaneConfig.PLANE_STATE_ATTR):Connect(function()
			if ctx.isStale() or advanced then return end
			evaluateActive()
		end))
		evaluateActive()
	end)

	task.spawn(function()
		local tries = 0
		while getBomberPrice() == nil and not ctx.isStale() and not advanced and tries < 100 do
			task.wait(0.2)
			tries += 1
		end
		if ctx.isStale() or advanced then return end
		evaluateActive()
	end)

	teardownHint = wireHintMirror(ctx)
	evaluateActive()
end

return PlaneUnlock
