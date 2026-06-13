--[[
	MapVisit tutorial (TutorialV2.Tutorials.MapVisit)
	order = 8

	Teaches the player that the Bus travels to other worlds. Once the player
	has at least 2 trophies (enough to unlock the first paid world), points an
	arrow at the Bus, and mirrors a hint panel onto TutorialGui's right panel
	while the World map UI is open.

	Complete condition: the player clicks GO to travel to an unlocked world.
	WorldGuiController fires the WorldTravelStarted bindable at that click (we
	can't observe our own outgoing TravelRequest:FireServer), and that's our
	completion signal.

	Data sources (all already in the game):
	  - Trophies attribute: server-set perfect-landing count.
	  - Bus model named "Bus" under workspace.__ActiveMap.
	  - OpenWorldGui remote: server fires it (prompt triggered) -> WorldGui opens.
	  - WorldTravelStarted bindable: fired by WorldGuiController on GO click.
]]--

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
local PANEL_NAME   = "MapVisit"   -- TutorialGui.MapVisit (dedicated frame)
local HINT_MSG     = "\u{1F30D} Unlock a new map and travel there \u{2014} yohoo!"

local function getTrophies(): number
	local t = player:GetAttribute("Trophies")
	return (typeof(t) == "number") and t or 0
end

-- Resolve the Bus model -> a part to aim at. May yield (map stream-in).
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

--------------------------------------------------------------------------------
-- Hint mirror on the World UI. Shows TutorialGui's right panel while the World
-- map panel is open. Same teardown shape as the other mirrors.
--------------------------------------------------------------------------------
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

	-- Completion: WorldGuiController fires WorldTravelStarted (a local bindable)
	-- the moment the player clicks GO on an unlocked world (right before it
	-- fires TravelRequest to the server). We can't observe our own outgoing
	-- FireServer, so this bindable is the completion signal.
	table.insert(ctx.bin, EventHub.WorldTravelStarted.Event:Connect(function()
		if ctx.isStale() then return end
		complete()
	end))

	teardownHint = wireHintMirror(ctx)
	evaluateActive()
end

return MapVisit
