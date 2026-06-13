--[[
	PetFusion tutorial (TutorialV2.Tutorials.PetFusion)
	order = 6

	Arrow at the pet fusion machine, but only when the player has at least one
	UNEQUIPPED pet to fuse (fusion rejects equipped pets server-side, so total
	count alone was the wrong signal). Completes when a fusion resolves --
	FuseController now fires the FusionDone bindable on a fuseResult.

	Unequipped count isn't a plain attribute, so it's derived from PetRemote
	"sync" payloads (pets + equipped) and seeded once via PetFunc getAll.

	ALSO mirrors a hint panel onto the TutorialGui.Fuse.RightPanel while the
	FuseGui MainFrame is open (same pattern as EggHatch's hint mirror), so the
	player sees what fusion does the moment they open the machine.

	Replaces TutorialConfig.PetFusion + ArrowBehavior.targetResolvers.fusion +
	the minPets machinery of TutorialController.
]]--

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

local MIN_UNEQUIPPED_PETS = 1  -- trigger when player has at least this many UNEQUIPPED pets

-- Debounce before showing the arrow: when a pet first becomes unequipped we wait
-- this long, and only show if it's STILL unequipped after. Re-equipping within the
-- window cancels the prompt (no flicker for players who immediately re-equip).
local SHOW_DELAY_SECONDS = 5  -- 5-6s feels right; bump to 6 for a longer grace period

-- Hint shown on the TutorialGui.Fuse panel while the fusion machine UI is open.
local HINT_MSG = "Fuse pets to boost their multiplier and value!"

-- Resolve the fusion machine (tagged "PetFusion"). May yield (map stream-in).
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

--------------------------------------------------------------------------------
-- Fuse GUI hint mirror (mirrors EggHatch's wireHintMirror). Shows a hint panel
-- on TutorialGui.Fuse.RightPanel while FuseGui.MainFrame is open.
--
-- Returns a `teardown()` function: disconnects the Visible listener and force-
-- hides the panel. Call it the moment the tutorial completes -- otherwise the
-- listener (which lives in ctx.bin until respawn) keeps re-showing the panel
-- every time the fuse frame opens, leaving it stuck on permanently.
--------------------------------------------------------------------------------
local function wireHintMirror(ctx)
	local playerGui = player:WaitForChild("PlayerGui")

	local visibleConn      -- the mainFrame Visible listener
	local hideFn           -- force-hide closure (set once GUIs resolve)
	local tornDown = false

	local function teardown()
		tornDown = true
		if visibleConn then
			visibleConn:Disconnect()
			visibleConn = nil
		end
		if hideFn then hideFn() end
	end

	-- These GUIs may not be present immediately; resolve in a task and bail if
	-- we go stale.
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
			-- Once torn down (tutorial complete) or stale (respawn), never show again.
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

		-- If teardown already ran while we were resolving, just hide and stop.
		if tornDown then hide() return end

		visibleConn = mainFrame:GetPropertyChangedSignal("Visible"):Connect(reconcile)
		table.insert(ctx.bin, visibleConn)
		-- Also hide on respawn teardown.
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
	local teardownHint   -- set by wireHintMirror below

	local function setCountFrom(pets, equipped)
		-- equipped is an array of petUIDs; build a lookup set for O(1) membership.
		local equippedSet = {}
		if type(equipped) == "table" then
			for _, uid in pairs(equipped) do
				equippedSet[uid] = true
			end
		end
		-- Count pets whose UID is NOT in the equipped set.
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
		if teardownHint then teardownHint() end   -- hide + disconnect the hint mirror
		ctx.reportStep("goToFusion")
		ctx.finish()
	end

	local function isActive(): boolean
		if unequippedPetCount < MIN_UNEQUIPPED_PETS then return false end  -- needs at least one unequipped pet
		return player:GetAttribute("PlayerState") == "Idle"
	end

	-- Debounced show state.
	local beamShown = false  -- arrow is currently visible
	local armed     = false  -- a delayed show is scheduled and not yet resolved/cancelled
	local armToken  = 0      -- bumped on cancel; invalidates any in-flight timer

	local function evaluateActive()
		if isActive() then
			-- Already visible, or already counting down: don't restart the timer.
			if beamShown or armed then return end
			armed = true
			armToken += 1
			local myToken = armToken
			task.delay(SHOW_DELAY_SECONDS, function()
				if myToken ~= armToken then return end  -- cancelled during the window
				armed = false
				if ctx.isStale() or advanced then return end
				if not isActive() then return end       -- re-equipped within the window -> skip
				local target = resolveFusionTarget(ctx.isStale)  -- may yield (map stream-in)
				if myToken ~= armToken then return end  -- cancelled while resolving
				if ctx.isStale() or advanced then return end
				if not isActive() then return end
				if target then
					Beam.show(target)
					beamShown = true
				end
			end)
		else
			-- Became inactive (re-equipped, or state left Idle): cancel pending + hide now.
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

	-- Pet count from PetRemote "sync".
	table.insert(ctx.bin, EventHub.PetRemote.OnClientEvent:Connect(function(action, pets, equipped)
		if ctx.isStale() or advanced then return end
		if action == "sync" then
			setCountFrom(pets, equipped)
			evaluateActive()
		end
	end))

	-- Seed the count once.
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

	-- Completion: the new FusionDone bindable (fired by FuseController on a
	-- fuseResult -- success OR a real fail where pets were consumed).
	table.insert(ctx.bin, EventHub.FusionDone.Event:Connect(function()
		if ctx.isStale() then return end
		complete()
	end))

	teardownHint = wireHintMirror(ctx)
	evaluateActive()
end

return PetFusion