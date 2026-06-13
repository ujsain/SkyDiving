--[[
	Shop tutorial (TutorialV2.Tutorials.Shop)
	order = 4

	Points the player at the glider shop once they can afford something
	(>= 50 coins) while grounded (Idle). A hint panel ("Buy new glider to have
	fun!") mirrors onto TutorialGui.Shop, but ONLY while GliderShopGUI is open
	(the proximity script enables it when the player walks up to the shop).
	Completes when they own a 2nd glider (fresh players own just "Umbrella") --
	tied to actually buying, not merely visiting.

	Replaces TutorialConfig.Shop + ArrowBehavior.targetResolvers.shop + the
	minCoins / minGliders branches of TutorialController.
]]--

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local MapConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("MapConfig"))

local Shared    = script.Parent.Parent:WaitForChild("Shared")
local Beam      = require(Shared:WaitForChild("Beam"))
local PanelView = require(Shared:WaitForChild("PanelView"))

local Shop = {
	id    = "Shop",
	order = 4,
	steps = { "goToShop" },
}

local MIN_COINS    = 800
local MIN_GLIDERS  = 2

local PANEL_NAME = "Shop"   -- TutorialGui.Shop (dedicated hint frame, same look as PlaneUnlock)
local HINT_MSG   = "Buy new glider to have fun !"

local function getCoins(): number
	local c = player:GetAttribute("Coins")
	return (typeof(c) == "number") and c or 0
end

-- OwnedGliders is a comma-separated string (default "Umbrella") -> fresh = 1.
local function ownedGliderCount(): number
	local raw = player:GetAttribute("OwnedGliders")
	if typeof(raw) ~= "string" or raw == "" then return 1 end
	local n = 0
	for _ in string.gmatch(raw, "[^,]+") do n += 1 end
	return n
end

-- Resolve the shop model -> a part to aim at. May yield (map stream-in).
local function resolveShopTarget(isStale)
	local shop = MapConfig.getShop()
	local tries = 0
	while not shop and not isStale() and tries < 50 do
		task.wait(0.1)
		shop = MapConfig.getShop()
		tries += 1
	end
	if not shop then return nil end
	if shop:IsA("Model") then
		return shop.PrimaryPart or shop:FindFirstChildWhichIsA("BasePart", true) or shop
	end
	return shop
end

--------------------------------------------------------------------------------
-- Hint mirror: show the "Buy new glider" panel ONLY while GliderShopGUI is open.
-- ProximityToggle sets GliderShopGUI.Enabled = true when the player walks up to
-- the shop and false once it slides closed, so .Enabled is the open signal.
-- Returns a teardown() so completion can disconnect + force-hide.
--------------------------------------------------------------------------------
local function wireShopPanelMirror(ctx)
	local playerGui = player:WaitForChild("PlayerGui")

	local tornDown   = false
	local enabledConn

	local function hide()
		PanelView.hideNamed(PANEL_NAME)
	end

	local function teardown()
		tornDown = true
		if enabledConn then enabledConn:Disconnect() enabledConn = nil end
		hide()
	end

	task.spawn(function()
		-- Wait for the shop GUI (cloned from StarterGui into PlayerGui at runtime).
		local shopGui = playerGui:FindFirstChild("GliderShopGUI")
		local tries = 0
		while not shopGui and not ctx.isStale() and not tornDown and tries < 200 do
			task.wait(0.1)
			shopGui = playerGui:FindFirstChild("GliderShopGUI")
			tries += 1
		end
		if ctx.isStale() or tornDown or not shopGui then return end

		local function reconcile()
			if tornDown or ctx.isStale() then hide() return end
			if shopGui.Enabled then
				PanelView.showNamed(PANEL_NAME, HINT_MSG)
			else
				hide()
			end
		end

		enabledConn = shopGui:GetPropertyChangedSignal("Enabled"):Connect(reconcile)
		table.insert(ctx.bin, enabledConn)
		table.insert(ctx.bin, function() hide() end)

		reconcile()  -- sync to current state (shop may already be open)
	end)

	return function() teardown() end
end

function Shop.run(ctx)
	if ctx.saved.steps.goToShop then
		ctx.finish()
		return
	end

	local advanced = false
	local teardownPanel

	local function complete()
		if advanced then return end
		advanced = true
		Beam.hide()
		if teardownPanel then teardownPanel() else PanelView.hideNamed(PANEL_NAME) end
		ctx.reportStep("goToShop")
		ctx.finish()
	end

	-- Already satisfied on load (returning player already owns enough gliders)?
	-- Complete silently instead of flashing a dead arrow.
	if ownedGliderCount() >= MIN_GLIDERS then
		complete()
		return
	end

	local function isActive(): boolean
		if getCoins() < MIN_COINS then return false end
		return player:GetAttribute("PlayerState") == "Idle"
	end

	local function evaluateActive()
		if isActive() then
			task.spawn(function()
				local target = resolveShopTarget(ctx.isStale)
				if ctx.isStale() or advanced then return end
				-- Re-check active in case state changed while resolving.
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

	table.insert(ctx.bin, player:GetAttributeChangedSignal("Coins"):Connect(function()
		if ctx.isStale() or advanced then return end
		evaluateActive()
	end))

	table.insert(ctx.bin, player:GetAttributeChangedSignal("OwnedGliders"):Connect(function()
		if ctx.isStale() or advanced then return end
		if ownedGliderCount() >= MIN_GLIDERS then
			complete()
		end
	end))

	-- Panel is gated purely on the shop UI being open, independent of the arrow.
	teardownPanel = wireShopPanelMirror(ctx)

	evaluateActive()
end

return Shop
