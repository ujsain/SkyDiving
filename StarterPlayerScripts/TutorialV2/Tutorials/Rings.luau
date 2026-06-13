--[[
	Rings tutorial (TutorialV2.Tutorials.Rings)
	order = 2

	Two steps:
	  passRings   -- fly through 2 rings within a SINGLE airborne window.
	               The panel shows "0/2", "1/2", ... via {progress}. Rings only
	               count while the panel window is open (onlyWhileActive), and
	               the count resets if you leave the window before finishing
	               (resetOnExit) so both rings must be in one dive.
	  passWingOver -- trivial: active in Gliding, completes on Landed.

	Replaces TutorialConfig.Rings + the event-count machinery in
	TutorialController (count / onlyWhileActive / resetOnExit / {progress}).
]]--

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local Shared    = script.Parent.Parent:WaitForChild("Shared")
local PanelView = require(Shared:WaitForChild("PanelView"))

local Rings = {
	id    = "Rings",
	order = 2,
	steps = { "passRings", "passWingOver" },
}

-- Which PlayerStates count as "airborne" for the passRings window.
local RING_STATES = { Skydiving = true, Gliding = true }
local RING_COUNT  = 2

function Rings.run(ctx)
	local startDone = ctx.saved.steps.passRings
	local wingDone  = ctx.saved.steps.passWingOver

	------------------------------------------------------------------
	-- Step 2 (passWingOver): active in Gliding, completes on Landed.
	------------------------------------------------------------------
	local function runWingOver()
		local advanced = false
		local function complete()
			if advanced then return end
			advanced = true
			ctx.reportStep("passWingOver")
			ctx.finish()
		end
		table.insert(ctx.bin, player:GetAttributeChangedSignal("PlayerState"):Connect(function()
			if ctx.isStale() or advanced then return end
			if player:GetAttribute("PlayerState") == "Landed" then
				complete()
			end
		end))
	end

	------------------------------------------------------------------
	-- Step 1 (passRings): counting window with reset-on-exit.
	------------------------------------------------------------------
	local function runPassRings()
		local advanced = false
		local got = 0

		local function isActive(): boolean
			return RING_STATES[player:GetAttribute("PlayerState")] == true
		end

		local function showPanel()
			local msg = ("Fly through %d/%d rings to grab coins!"):format(got, RING_COUNT)
			PanelView.show("right", msg)
		end

		local function complete()
			if advanced then return end
			advanced = true
			PanelView.hide()
			ctx.reportStep("passRings")
			-- advance to step 2
			if wingDone then
				ctx.finish()
			else
				runWingOver()
			end
		end

		local function evaluateActive()
			if isActive() then
				showPanel()
			else
				-- left the window before finishing -> reset progress
				if got > 0 then got = 0 end
				PanelView.hide()
			end
		end

		table.insert(ctx.bin, player:GetAttributeChangedSignal("PlayerState"):Connect(function()
			if ctx.isStale() or advanced then return end
			evaluateActive()
		end))

		table.insert(ctx.bin, EventHub.ringPassed.Event:Connect(function()
			if ctx.isStale() or advanced then return end
			if not isActive() then return end   -- onlyWhileActive
			got += 1
			showPanel()   -- refresh "1/2" -> "2/2"
			if got >= RING_COUNT then
				complete()
			end
		end))

		evaluateActive()
	end

	------------------------------------------------------------------
	-- Resume routing.
	------------------------------------------------------------------
	if startDone and wingDone then
		ctx.finish()
	elseif startDone then
		runWingOver()
	else
		runPassRings()
	end
end

return Rings
