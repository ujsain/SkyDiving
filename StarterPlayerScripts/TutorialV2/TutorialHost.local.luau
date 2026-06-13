--[[
	TutorialHost (TutorialV2.TutorialHost)

	The "dumb" runner. Knows NOTHING about any specific tutorial -- no planes,
	coins, pets, panels. Its whole job:

	  1. On spawn: fetch saved progress ONCE, collect tutorial modules from the
	     Tutorials folder, sort by their `order` field.
	  2. Run them STRICTLY SEQUENTIALLY: start a module, wait for it to call
	     ctx.finish(), then start the next. (This is why two tutorials that
	     share a PlayerState -- e.g. Skydive's "skydiving" step and Rings'
	     "passRings" step -- never fight over the single panel.)
	  3. On respawn: bump a token (modules' ctx.isStale() goes true), empty the
	     shared bin (auto-disconnects every connection a module registered),
	     and restart from saved progress.

	Each tutorial module is a ModuleScript in TutorialV2.Tutorials returning:
	  {
	    id    = "Skydive",
	    order = 1,
	    run   = function(ctx) ... end,
	  }

	The ctx handed to run():
	  ctx.saved       -> this tutorial's saved slice { completed, steps = {...} }
	  ctx.reportStep  -> function(stepId): fire TutorialStepDone to the server
	  ctx.finish      -> function(): "whole tutorial done; start the next one"
	  ctx.bin         -> array; push connections/instances here for auto-cleanup
	  ctx.isStale     -> function(): true once the player respawned; bail if yielding

	Add a tutorial = drop a ModuleScript in Tutorials. Remove one = delete it.
	The host never changes.

	NOTE: created Disabled. Enable this (and disable the old system) to switch.
]]--

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local TutorialStepDone    = EventHub.TutorialStepDone
local GetTutorialProgress = EventHub.GetTutorialProgress

--------------------------------------------------------------------------------
-- Collect + sort modules once (folder contents don't change at runtime).
--------------------------------------------------------------------------------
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

--------------------------------------------------------------------------------
-- Per-run state. A "run" is one character life; rebuilt on respawn.
--------------------------------------------------------------------------------
local runToken = 0
local activeBin = {}

local function emptyBin()
	for _, item in ipairs(activeBin) do
		-- Support both RBXScriptConnections and anything with :Disconnect/:Destroy.
		if typeof(item) == "RBXScriptConnection" then
			item:Disconnect()
		elseif type(item) == "table" and type(item.Disconnect) == "function" then
			item:Disconnect()
		elseif typeof(item) == "Instance" then
			item:Destroy()
		elseif type(item) == "function" then
			pcall(item)   -- custom teardown callback
		end
	end
	table.clear(activeBin)
end

--- Has every step this module defines been saved as done?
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

--------------------------------------------------------------------------------
-- Bootstrap one character life.
--------------------------------------------------------------------------------
local function run()
	runToken += 1
	local myToken = runToken

	emptyBin()   -- tear down anything from the previous life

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
		if not mod then return end   -- all tutorials done

		local saved = progress[mod.id] or { completed = false, steps = {} }
		if type(saved.steps) ~= "table" then saved.steps = {} end

		-- Skip a fully-complete tutorial without starting it. Prefer the saved
		-- `completed` flag; fall back to checking the module's declared steps.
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
			if finished then return end   -- idempotent: ignore double-finish
			finished = true
			runNext()
		end

		local ok, err = pcall(mod.run, ctx)
		if not ok then
			warn(("[TutorialHost] Tutorial %s errored: %s"):format(tostring(mod.id), tostring(err)))
			-- Don't let one broken tutorial wedge the chain; move on.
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
