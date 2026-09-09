local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local Shared    = script.Parent.Parent:WaitForChild("Shared")
local Beam      = require(Shared:WaitForChild("Beam"))
local PanelView = require(Shared:WaitForChild("PanelView"))

local MapVisit = {
	id    = "MapVisit",
	order = 7,
	steps = { "visitMap" },
}

local MIN_TROPHIES = 6
local PANEL_NAME   = "MapVisit"
local HINT_MSG     = "\u{1F30D} Unlock a new map and travel there \u{2014} yohoo!"

local function getTrophies(): number
	local t = player:GetAttribute("Trophies")
	return (typeof(t) == "number") and t or 0
end

local function resolveBusTarget(isStale)
	local function pick()
		local activeMap = workspace:FindFirstChild("__ActiveMap")
		if not activeMap then return nil end
		local bus = activeMap:FindFirstChild("Bus")
		if not bus then
			for _, d in ipairs(activeMap:GetDescendants()) do
				if d.Name == "Bus" and d:IsA("Model") then bus = d break end
			end
		end
		return bus
	end
	local model = pick()
	local tries = 0
	while not model and not isStale() and tries < 50 do
		task.wait(0.1)
		model = pick()
		tries += 1
	end
	if not model then return nil end
	if model:IsA("Model") then
		return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true) or model
	end
	return model
end

local function wireHintMirror(ctx)
	local playerGui = player:WaitForChild("PlayerGui")

	local conns = {}
	local hideFn
	local tornDown = false

	local function teardown()
		tornDown = true
		for _, c in ipairs(conns) do c:Disconnect() end
		table.clear(conns)
		if hideFn then hideFn() end
	end

	task.spawn(function()
		local function waitForChild(parent, name)
			local found = parent:FindFirstChild(name)
			local tries = 0
			while not found and not ctx.isStale() and not tornDown and tries < 200 do
				task.wait(0.1)
				found = parent:FindFirstChild(name)
				tries += 1
			end
			return found
		end

		local worldGui = waitForChild(playerGui, "WorldGui")
		if ctx.isStale() or tornDown or not worldGui then return end
		local panel = worldGui:FindFirstChild("Panel")
		if not panel then return end

		local function hide() PanelView.hideNamed(PANEL_NAME) end
		hideFn = hide

		local function reconcile()
			if tornDown or ctx.isStale() then hide() return end
			if panel.Visible then
				PanelView.showNamed(PANEL_NAME, HINT_MSG)
			else
				hide()
			end
		end

		if tornDown then hide() return end

		local c = panel:GetPropertyChangedSignal("Visible"):Connect(reconcile)
		table.insert(conns, c)
		table.insert(ctx.bin, c)
		table.insert(ctx.bin, function() hide() end)

		hide()
		reconcile()
	end)

	return teardown
end

function MapVisit.run(ctx)
	if ctx.saved.steps.visitMap then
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
		ctx.reportStep("visitMap")
		ctx.finish()
	end

	local function isActive(): boolean
		if getTrophies() < MIN_TROPHIES then return false end
		return player:GetAttribute("PlayerState") == "Idle"
	end

	local function evaluateActive()
		if isActive() then
			task.spawn(function()
				local target = resolveBusTarget(ctx.isStale)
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
	table.insert(ctx.bin, player:GetAttributeChangedSignal("Trophies"):Connect(function()
		if ctx.isStale() or advanced then return end
		evaluateActive()
	end))

	table.insert(ctx.bin, EventHub.WorldTravelStarted.Event:Connect(function()
		if ctx.isStale() then return end
		complete()
	end))

	teardownHint = wireHintMirror(ctx)
	evaluateActive()
end

return MapVisit
