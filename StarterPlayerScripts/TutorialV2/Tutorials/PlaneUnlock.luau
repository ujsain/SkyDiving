--[[
	PlaneUnlock tutorial (TutorialV2.Tutorials.PlaneUnlock)
	order = 7

	Teaches the player they can buy locked planes to reach new heights. Points
	an arrow at the Bomber Plane while it's locked, and mirrors a hint panel
	onto TutorialGui's right panel while the plane-unlock UI is open.

	Skip / complete condition: the player owns ANY purchased plane. The unlock
	service only writes a key to UnlockedPlanes after a real (paid) purchase --
	free/default planes short-circuit without being added -- so a NON-EMPTY
	synced owned-set means "has already learned how to buy a plane", and the
	tutorial retires.

	Data sources (all already in the game):
	  - PlaneUnlockSync remote: server pushes the owned-set { ["Map1_Bomber Plane"]=true }
	    on join and after each purchase.
	  - NearLockedPlane attribute: server sets it (string plane name) while the
	    player stands near a locked plane; that's what opens PlaneUnlockGui.
	  - CutscenePlane tag: every plane model in the workspace carries it.
]]--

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
local PANEL_NAME   = "PlaneUnlock"   -- TutorialGui.PlaneUnlock (dedicated frame)
local HINT_MSG     = "\u{2708}\u{FE0F} You can buy a new plane to reach new heights!"

-- Find the Bomber Plane model in the workspace (tagged CutscenePlane).
local function findPlaneModel()
	for _, m in ipairs(CollectionService:GetTagged("CutscenePlane")) do
		if m.Name == TARGET_PLANE and m:IsDescendantOf(workspace) then
			return m
		end
	end
	return nil
end

-- Read the Bomber Plane's price from its PlanePrice IntValue. Returns nil if
-- the model/price isn't resolvable yet (caller treats nil as "don't know yet").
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

-- Resolve the Bomber Plane model -> a part to aim at. May yield (map stream-in).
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

--------------------------------------------------------------------------------
-- Hint mirror on the plane-unlock UI. Same shape as the EggHatch mirror:
-- shows TutorialGui's right panel while PlaneUnlockGui.LockFrame is visible,
-- and exposes a teardown() so completion can disconnect + force-hide it.
--------------------------------------------------------------------------------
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

		-- Hint uses this tutorial's OWN dedicated panel (TutorialGui.PlaneUnlock).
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
		-- chain both into teardown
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

	-- Already owns a plane? Skip immediately (learned the mechanic). The server
	-- sets OwnsAnyPlane on join and after every purchase, so this is race-free.
	if player:GetAttribute("OwnsAnyPlane") == true then
		complete()
		return
	end

	local function isActive(): boolean
		if player:GetAttribute("PlayerState") ~= "Idle" then return false end
		-- Coin gate: only point at the plane once the player can actually afford
		-- the Bomber Plane. If the price isn't resolvable yet (map still loading),
		-- treat it as not-yet-affordable so we don't flash an arrow prematurely.
		local price = getBomberPrice()
		if price == nil then return false end
		-- Plane gate: mirror Skydive's planeAvailable check. Don't show the arrow
		-- while the Bomber Plane is InAir -- the PlaneUnlockGui closes then too.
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

	-- Completion: the moment the player buys ANY plane, OwnsAnyPlane flips true.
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

	-- Re-evaluate when coins change so the arrow appears the moment the player
	-- can afford the Bomber Plane.
	table.insert(ctx.bin, player:GetAttributeChangedSignal("Coins"):Connect(function()
		if ctx.isStale() or advanced then return end
		evaluateActive()
	end))

	-- Re-evaluate when the Bomber Plane itself enters or leaves the workspace
	-- (map change, streaming). Mirrors Skydive's pattern of watching the target
	-- object directly, not just player attributes.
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

	-- Watch the Bomber Plane's PlaneState so the arrow hides the moment it goes
	-- InAir (plane in use; PlaneUnlockGui closes too). Mirrors Skydive's
	-- planeAvailable watcher exactly.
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

	-- If the plane's price isn't resolvable at start (map still streaming in),
	-- neither the state nor coin listeners will re-fire just because the price
	-- arrived. Poll briefly until the price is known, then re-evaluate once.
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
