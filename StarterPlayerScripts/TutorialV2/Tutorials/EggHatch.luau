local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local CollectionService  = game:GetService("CollectionService")

local player = Players.LocalPlayer

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local Shared = script.Parent.Parent:WaitForChild("Shared")
local Beam   = require(Shared:WaitForChild("Beam"))

local EggHatch = {
	id    = "EggHatch",
	order = 5,
	steps = { "hatchBasicEgg" },
}

local MIN_COINS    = 30000
local BASIC_EGG_ID = "Basic Egg"
local HINT_MSG     = "Tap HATCH to open your egg!"

local function getCoins(): number
	local c = player:GetAttribute("Coins")
	return (typeof(c) == "number") and c or 0
end

local function resolveEggTarget(isStale)
	local function pick()
		local fallback
		for _, egg in ipairs(CollectionService:GetTagged("Egg")) do
			if egg:IsDescendantOf(workspace) then
				fallback = fallback or egg
				local idVal = egg:FindFirstChild("EggId")
				if idVal and idVal.Value == BASIC_EGG_ID then
					return egg
				end
			end
		end
		return fallback
	end
	local egg = pick()
	local tries = 0
	while not egg and not isStale() and tries < 50 do
		task.wait(0.1)
		egg = pick()
		tries += 1
	end
	if not egg then return nil end
	if egg:IsA("Model") then
		return egg.PrimaryPart or egg:FindFirstChildWhichIsA("BasePart", true) or egg
	end
	return egg
end

local function wireHintMirror(ctx)
	local playerGui = player:WaitForChild("PlayerGui")

	local visibleConn
	local hideFn
	local tornDown = false

	local function teardown()
		tornDown = true
		if visibleConn then
			visibleConn:Disconnect()
			visibleConn = nil
		end
		if hideFn then hideFn() end
	end

	task.spawn(function()
		local function waitForDescendant(name)
			local found = playerGui:FindFirstChild(name, true)
			local tries = 0
			while not found and not ctx.isStale() and not tornDown and tries < 200 do
				task.wait(0.1)
				found = playerGui:FindFirstChild(name, true)
				tries += 1
			end
			return found
		end

		local eggGui = waitForDescendant("EggHatchGui")
		if ctx.isStale() or tornDown or not eggGui then return end
		local mainFrame = eggGui:FindFirstChild("MainFrame")
		local tGui = playerGui:FindFirstChild("TutorialGui")
		if not (mainFrame and tGui) then return end
		local eggPanel = tGui:FindFirstChild("EggHatch")
		local rightPanel = eggPanel and eggPanel:FindFirstChild("RightPanel")
		if not rightPanel then return end

		local back = rightPanel:FindFirstChild("BackImage")
		local msgLabel = back and back:FindFirstChild("Message")
		if not (msgLabel and msgLabel:IsA("TextLabel")) then
			msgLabel = rightPanel:FindFirstChildWhichIsA("TextLabel", true)
		end
		if msgLabel then msgLabel.Text = HINT_MSG end

		local function hide()
			rightPanel.Visible = false
		end
		hideFn = hide

		local function reconcile()
			if tornDown or ctx.isStale() then
				hide()
				return
			end
			if mainFrame.Visible then
				tGui.Enabled = true
				eggPanel.Visible = true
				rightPanel.Visible = true
			else
				hide()
			end
		end

		if tornDown then hide() return end

		visibleConn = mainFrame:GetPropertyChangedSignal("Visible"):Connect(reconcile)
		table.insert(ctx.bin, visibleConn)
		table.insert(ctx.bin, function() hide() end)

		hide()
		reconcile()
	end)

	return teardown
end

function EggHatch.run(ctx)
	if ctx.saved.steps.hatchBasicEgg then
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
		ctx.reportStep("hatchBasicEgg")
		ctx.finish()
	end

	local function isActive(): boolean
		if getCoins() < MIN_COINS then return false end
		return player:GetAttribute("PlayerState") == "Idle"
	end

	local function evaluateActive()
		if isActive() then
			task.spawn(function()
				local target = resolveEggTarget(ctx.isStale)
				if ctx.isStale() or advanced then return end
				if not isActive() then return end
				if target then Beam.show(target) end
			end)
		else
			Beam.hide()
		end
	end

	table.insert(ctx.bin, player:GetAttributeChangedSignal("PlayerState"):Connect(function()
		if ctx.isStale() or advanced then return end
		evaluateActive()
	end))
	table.insert(ctx.bin, player:GetAttributeChangedSignal("Coins"):Connect(function()
		if ctx.isStale() or advanced then return end
		evaluateActive()
	end))

	table.insert(ctx.bin, EventHub.EggHatched.Event:Connect(function()
		if ctx.isStale() then return end
		complete()
	end))

	teardownHint = wireHintMirror(ctx)
	evaluateActive()
end

return EggHatch
