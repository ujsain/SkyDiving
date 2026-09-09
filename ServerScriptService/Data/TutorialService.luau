local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")

local DataManager    = require(ServerScriptService.Data.DataManager)
local EventHub       = require(ReplicatedStorage:WaitForChild("EventHub"))
local TutorialConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("TutorialConfig"))

local TutorialService = {}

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

local function allStepsDone(tutorialId: string, record): boolean
	for _, stepId in ipairs(TutorialConfig.stepIds(tutorialId)) do
		if not record.steps[stepId] then
			return false
		end
	end
	return true
end

local function completionAttr(tutorialId: string): string
	return "Tutorial_" .. tutorialId .. "_Done"
end

local function pushCompletionAttr(player: Player, tutorialId: string)
	player:SetAttribute(completionAttr(tutorialId), true)
end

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
		return false
	end

	record.steps[stepId] = true
	if allStepsDone(tutorialId, record) then
		record.completed = true
		pushCompletionAttr(player, tutorialId)
	end

	print(("[TutorialService] Saved step %s.%s for %s (completed=%s)")
		:format(tutorialId, stepId, player.Name, tostring(record.completed)))
	return true
end

function TutorialService.Init()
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

	EventHub.TutorialStepDone.OnServerEvent:Connect(function(player: Player, tutorialId, stepId)
		if type(tutorialId) ~= "string" or type(stepId) ~= "string" then return end
		markStepDone(player, tutorialId, stepId)
	end)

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
