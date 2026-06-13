--[[
	Wind tutorial (TutorialV2.Tutorials.Wind)
	order = 3

	One step: while gliding, a panel tells the player to steer against the wind.
	Completes when they land. Replaces TutorialConfig.Wind.
]]--

local Players = game:GetService("Players")
local player  = Players.LocalPlayer

local Shared    = script.Parent.Parent:WaitForChild("Shared")
local PanelView = require(Shared:WaitForChild("PanelView"))

local Wind = {
	id    = "Wind",
	order = 3,
	steps = { "handleWind" },
}

local MSG = "\u{1F4A8} Wind is pushing your glider! Steer against it to reach the center."

function Wind.run(ctx)
	if ctx.saved.steps.handleWind then
		ctx.finish()
		return
	end

	local advanced = false

	local function evaluateActive()
		if player:GetAttribute("PlayerState") == "Gliding" then
			PanelView.show("bottom", MSG)
		else
			PanelView.hide()
		end
	end

	local function complete()
		if advanced then return end
		advanced = true
		PanelView.hide()
		ctx.reportStep("handleWind")
		ctx.finish()
	end

	table.insert(ctx.bin, player:GetAttributeChangedSignal("PlayerState"):Connect(function()
		if ctx.isStale() or advanced then return end
		evaluateActive()
		if player:GetAttribute("PlayerState") == "Landed" then
			complete()
		end
	end))

	evaluateActive()
end

return Wind
