local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local CollectionService  = game:GetService("CollectionService")

local player = Players.LocalPlayer

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local Shared = script.Parent.Parent:WaitForChild("Shared")
local Beam   = require(Shared:WaitForChild("Beam"))

local PetFusion = {
	id    = "PetFusion",
	order = 8,
	steps = { "goToFusion" },
}

local MIN_UNEQUIPPED_PETS = 1

local SHOW_DELAY_SECONDS = 5

local HINT_MSG = "Fuse pets to boost their multiplier and value!"

local function resolveFusionTarget(isStale)
	local function pick()
		for _, m in ipairs(CollectionService:GetTagged("PetFusion")) do
			if m:IsDescendantOf(workspace) then
				return m
			end
		end
		return nil
	end
	local machine = pick()
	local tries = 0
	while not machine and not isStale() and tries < 50 do
		task.wait(0.1)
		machine = pick()
		tries += 1
	end
	if not machine then return nil end
	if machine:IsA("Model") then
		return machine.PrimaryPart or machine:FindFirstChildWhichIsA("BasePart", true) or machine
	end
	return machine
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

		local fuseGui = waitForDescendant("FuseGui")
		if ctx.isStale() or tornDown or not fuseGui then return end
		local mainFrame = fuseGui:FindFirstChild("MainFrame")
		local tGui = playerGui:FindFirstChild("TutorialGui")
		if not (mainFrame and tGui) then return end
		local fusePanel = tGui:FindFirstChild("Fuse")
		local rightPanel = fusePanel and fusePanel:FindFirstChild("RightPanel")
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
				fusePanel.Visible = true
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

function PetFusion.run(ctx)
	if ctx.saved.steps.goToFusion then
		ctx.finish()
		return
	end

	local advanced = false
	local unequippedPetCount = 0
	local teardownHint

	local function setCountFrom(pets, equipped)
		local equippedSet = {}
		if type(equipped) == "table" then
			for _, uid in pairs(equipped) do
				equippedSet[uid] = true
			end
		end
		local count = 0
		if type(pets) == "table" then
			for uid in pairs(pets) do
				if not equippedSet[uid] then
					count += 1
				end
			end
		end
		unequippedPetCount = count
	end

	local function complete()
		if advanced then return end
		advanced = true
		Beam.hide()
		if teardownHint then teardownHint() end
		ctx.reportStep("goToFusion")
		ctx.finish()
	end

	local function isActive(): boolean
		if unequippedPetCount < MIN_UNEQUIPPED_PETS then return false end
		return player:GetAttribute("PlayerState") == "Idle"
	end

	local beamShown = false
	local armed     = false
	local armToken  = 0

	local function evaluateActive()
		if isActive() then
			if beamShown or armed then return end
			armed = true
			armToken += 1
			local myToken = armToken
			task.delay(SHOW_DELAY_SECONDS, function()
				if myToken ~= armToken then return end
				armed = false
				if ctx.isStale() or advanced then return end
				if not isActive() then return end
				local target = resolveFusionTarget(ctx.isStale)
				if myToken ~= armToken then return end
				if ctx.isStale() or advanced then return end
				if not isActive() then return end
				if target then
					Beam.show(target)
					beamShown = true
				end
			end)
		else
			armToken += 1
			armed = false
			beamShown = false
			Beam.hide()
		end
	end

	table.insert(ctx.bin, player:GetAttributeChangedSignal("PlayerState"):Connect(function()
		if ctx.isStale() or advanced then return end
		evaluateActive()
	end))

	table.insert(ctx.bin, EventHub.PetRemote.OnClientEvent:Connect(function(action, pets, equipped)
		if ctx.isStale() or advanced then return end
		if action == "sync" then
			setCountFrom(pets, equipped)
			evaluateActive()
		end
	end))

	task.spawn(function()
		local ok, pets, equipped = pcall(function()
			return EventHub.PetFunc:InvokeServer("getAll")
		end)
		if ctx.isStale() or advanced then return end
		if ok then
			setCountFrom(pets, equipped)
			evaluateActive()
		end
	end)

	table.insert(ctx.bin, EventHub.FusionDone.Event:Connect(function()
		if ctx.isStale() then return end
		complete()
	end))

	teardownHint = wireHintMirror(ctx)
	evaluateActive()
end

return PetFusion
