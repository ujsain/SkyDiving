-- TrophyHideWhenLanded
-- When the player scores 100 AND is in the "Landed" state, hides the Trophy
-- (Transparency = 1). In any other state, or after a non-perfect landing, the
-- Trophy is shown (Transparency = 0).
--
-- NOTE: the perfect-score event (showLandingScore) and the PlayerState change
-- to "Landed" arrive in a non-deterministic order. The state (driven by the
-- humanoid touching ground) usually wins the race by ~80ms over the score
-- (computed by a post-landing raycast). So BOTH events must re-evaluate the
-- hide condition via a shared refresh function — otherwise whichever arrives
-- second is ignored and the trophy never hides.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local EventHub         = require(ReplicatedStorage:WaitForChild("EventHub"))
local showLandingScore = EventHub.showLandingScore
local player           = Players.LocalPlayer

-- Latest known landing result + state. Both events update one of these, then
-- call refreshTrophy() so the condition is re-checked regardless of order.
local lastScoreWasPerfect = false
local currentState        = player:GetAttribute("PlayerState")

-- Lazily resolve the Trophy MODEL inside the active map.
-- MapService clones <Map>.Content into Workspace as "__ActiveMap".
--
-- IMPORTANT: with StreamingEnabled the podium sits ~1.2k studs from the spawn,
-- so the trophy is NOT replicated to the client at join time. We must NOT do a
-- one-shot lookup-or-bail here -- instead we resolve on demand. By the time the
-- player actually lands they are standing on the podium, so it is guaranteed to
-- be streamed in. The result is cached once found.
local cachedTrophyModel = nil
local function getTrophyModel()
	if cachedTrophyModel and cachedTrophyModel.Parent then
		return cachedTrophyModel
	end
	local activeMap = Workspace:FindFirstChild("__ActiveMap")
	if not activeMap then return nil end
	local podium = activeMap:FindFirstChild("Podium")
	if not podium then return nil end
	local trophyModel = podium:FindFirstChild("Trophy")
	if not trophyModel then return nil end
	cachedTrophyModel = trophyModel
	return trophyModel
end

-- Helper: set transparency for every BasePart in the Trophy model
local function setTrophyTransparency(value)
	local model = getTrophyModel()
	if not model then
		-- Not streamed in yet -- nothing to do. When it streams back in it
		-- arrives from the server at its default transparency anyway.
		return
	end
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Transparency = value
		end
	end
end

-- Single source of truth: hide only when perfect AND landed; otherwise show.
local function refreshTrophy()
	if currentState == "Landed" and lastScoreWasPerfect then
		setTrophyTransparency(1)
	else
		setTrophyTransparency(0)
	end
end

-- 1. Landing score (may arrive AFTER the state already settled on "Landed")
showLandingScore.Event:Connect(function(score, _label, _color)
	lastScoreWasPerfect = (score == 100)
	refreshTrophy()
end)

-- 2. PlayerState changes
player:GetAttributeChangedSignal("PlayerState"):Connect(function()
	local newState = player:GetAttribute("PlayerState")

	-- Clear the perfect flag the moment the player LEAVES "Landed" (i.e. starts
	-- a new jump), so a stale "true" can't hide the trophy on a later
	-- non-perfect landing.
	if currentState == "Landed" and newState ~= "Landed" then
		lastScoreWasPerfect = false
	end

	currentState = newState
	refreshTrophy()
end)
