local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local TutorialStepDone    = EventHub.TutorialStepDone
local GetTutorialProgress = EventHub.GetTutorialProgress

local modules = {}
for _, m in ipairs(script.Parent:WaitForChild("Tutorials"):GetChildren()) do
	if m:IsA("ModuleScript") then
		local ok, mod = pcall(require, m)
		if ok and type(mod) == "table" and type(mod.run) == "function" and mod.id then
			table.insert(modules, mod)
		else
			warn("[TutorialHost] Skipping invalid tutorial module: " .. m.Name)
		end
	end
end
table.sort(modules, function(a, b)
	return (a.order or math.huge) < (b.order or math.huge)
end)

local runToken = 0
local activeBin = {}

local function emptyBin()
	for _, item in ipairs(activeBin) do
		if typeof(item) == "RBXScriptConnection" then
			item:Disconnect()
		elseif type(item) == "table" and type(item.Disconnect) == "function" then
			item:Disconnect()
		elseif typeof(item) == "Instance" then
			item:Destroy()
		elseif type(item) == "function" then
			pcall(item)
		end
	end
	table.clear(activeBin)
end

local function allStepsDone(savedSlice, stepIds): boolean
	if type(stepIds) ~= "table" then return false end
	for _, id in ipairs(stepIds) do
		if not (savedSlice.steps and savedSlice.steps[id]) then
			return false
		end
	end
	return true
end

local function fetchProgress()
	local ok, result = pcall(function()
		return GetTutorialProgress:InvokeServer()
	end)
	if ok and type(result) == "table" then
		return result
	end
	return {}
end

local function run()
	runToken += 1
	local myToken = runToken

	emptyBin()

	local character = player.Character or player.CharacterAdded:Wait()
	character:WaitForChild("HumanoidRootPart")

	local progress = fetchProgress()
	if myToken ~= runToken then return end

	local i = 0
	local runNext
	runNext = function()
		if myToken ~= runToken then return end
		i += 1
		local mod = modules[i]
		if not mod then return end

		local saved = progress[mod.id] or { completed = false, steps = {} }
		if type(saved.steps) ~= "table" then saved.steps = {} end

		if saved.completed == true
			or (mod.steps and allStepsDone(saved, mod.steps)) then
			runNext()
			return
		end

		local ctx = {}
		ctx.saved = saved
		ctx.bin   = activeBin
		ctx.reportStep = function(stepId)
			TutorialStepDone:FireServer(mod.id, stepId)
		end
		ctx.isStale = function()
			return myToken ~= runToken
		end
		local finished = false
		ctx.finish = function()
			if finished then return end
			finished = true
			runNext()
		end

		local ok, err = pcall(mod.run, ctx)
		if not ok then
			warn(("[TutorialHost] Tutorial %s errored: %s"):format(tostring(mod.id), tostring(err)))
			ctx.finish()
		end
	end
	runNext()
end

player.CharacterAdded:Connect(function()
	task.defer(run)
end)

if player.Character then
	task.defer(run)
end
