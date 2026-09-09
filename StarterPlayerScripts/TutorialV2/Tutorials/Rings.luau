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

local RING_STATES = { Skydiving = true, Gliding = true }
local RING_COUNT  = 2

function Rings.run(ctx)
	local startDone = ctx.saved.steps.passRings
	local wingDone  = ctx.saved.steps.passWingOver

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
			if not isActive() then return end
			got += 1
			showPanel()
			if got >= RING_COUNT then
				complete()
			end
		end))

		evaluateActive()
	end

	if startDone and wingDone then
		ctx.finish()
	elseif startDone then
		runWingOver()
	else
		runPassRings()
	end
end

return Rings
