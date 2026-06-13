--[[
	TutorialService (ServerScriptService.Data.TutorialService)

	Generic, data-driven tutorial persistence. Knows nothing about specific
	tutorials — it reads TutorialConfig to validate what the client reports
	and writes progress into the player's profile, one step at a time.

	Responsibilities:
	  - Answer GetTutorialProgress (RemoteFunction) so the client can resume.
	  - Accept TutorialStepDone(tutorialId, stepId), validate against config,
	    persist that single step, and flip `completed` when all steps are done.
]]--

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")

local DataManager    = require(ServerScriptService.Data.DataManager)
local EventHub       = require(ReplicatedStorage:WaitForChild("EventHub"))
local TutorialConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("TutorialConfig"))

local TutorialService = {}

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

--- Ensure profile.Data.TutorialProgress[tutorialId] exists and return it.
local function getTutorialRecord(profile, tutorialId: string)
	local progress = profile.Data.TutorialProgress
	if not progress then
		progress = {}
		profile.Data.TutorialProgress = progress
	end
	local record = progress[tutorialId]
	if not record then
		record = { completed = false, steps = {} }
		progress[tutorialId] = record
	end
	if type(record.steps) ~= "table" then
		record.steps = {}
	end
	return record
end

--- Returns true if every step id defined for the tutorial is marked done.
local function allStepsDone(tutorialId: string, record): boolean
	for _, stepId in ipairs(TutorialConfig.stepIds(tutorialId)) do
		if not record.steps[stepId] then
			return false
		end
	end
	return true
end

--- Attribute name a tutorial's completion is mirrored to, e.g.
--- "Skydive" -> "Tutorial_Skydive_Done". Gameplay scripts (RingPassClient,
--- future WindEffect gate, etc.) read this to gate features per player.
local function completionAttr(tutorialId: string): string
	return "Tutorial_" .. tutorialId .. "_Done"
end

--- Mirror a tutorial's `completed` flag onto a Player attribute so clients
--- can react live (and read it on join). Only ever sets true.
local function pushCompletionAttr(player: Player, tutorialId: string)
	player:SetAttribute(completionAttr(tutorialId), true)
end

--- Persist a single completed step. Returns true if newly written.
local function markStepDone(player: Player, tutorialId: string, stepId: string): boolean
	if not TutorialConfig.isValidStep(tutorialId, stepId) then
		warn(("[TutorialService] Rejected unknown step %s.%s from %s")
			:format(tostring(tutorialId), tostring(stepId), player.Name))
		return false
	end

	local profile = DataManager.GetProfile(player)
	if not profile then return false end

	local record = getTutorialRecord(profile, tutorialId)
	if record.steps[stepId] then
		return false -- already saved; idempotent
	end

	record.steps[stepId] = true
	if allStepsDone(tutorialId, record) then
		record.completed = true
		pushCompletionAttr(player, tutorialId)  -- mirror to attribute for gating
	end

	print(("[TutorialService] Saved step %s.%s for %s (completed=%s)")
		:format(tutorialId, stepId, player.Name, tostring(record.completed)))
	return true
end

--------------------------------------------------------------------------------
-- Init
--------------------------------------------------------------------------------
function TutorialService.Init()
	-- Client asks for its saved progress on join so it can resume from the
	-- correct step. Returns the whole TutorialProgress table (safe to expose:
	-- it only contains this player's own completion flags).
	--
	-- IMPORTANT: the client may invoke this BEFORE the player's profile has
	-- finished loading from the DataStore (StartSessionAsync is async). If we
	-- returned {} in that window the client would think nothing is done and
	-- replay a finished tutorial. So we wait for the profile (with a timeout)
	-- and only fall back to {} if it genuinely never arrives.
	EventHub.GetTutorialProgress.OnServerInvoke = function(player: Player)
		local profile = DataManager.GetProfile(player)
		if not profile then
			local deadline = os.clock() + 15
			repeat
				task.wait(0.1)
				profile = DataManager.GetProfile(player)
			until profile or os.clock() > deadline or player.Parent == nil
		end
		if not profile then return {} end
		return profile.Data.TutorialProgress or {}
	end

	-- Client reports a completed step. Validated against config, then saved.
	EventHub.TutorialStepDone.OnServerEvent:Connect(function(player: Player, tutorialId, stepId)
		if type(tutorialId) ~= "string" or type(stepId) ~= "string" then return end
		markStepDone(player, tutorialId, stepId)
	end)

	-- On join, mirror already-completed tutorials onto attributes so returning
	-- players have the correct gates set without needing to redo anything.
	DataManager.ProfileReady:Connect(function(player: Player)
		local profile = DataManager.GetProfile(player)
		if not profile then return end
		local progress = profile.Data.TutorialProgress
		if type(progress) ~= "table" then return end
		for tutorialId, record in pairs(progress) do
			if type(record) == "table" and record.completed then
				pushCompletionAttr(player, tutorialId)
			end
		end
	end)
end

return TutorialService