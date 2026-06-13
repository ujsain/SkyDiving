-- LandingFlagClient
-- Plants a client-only flag marker showing the player's all-time best score,
-- at the position where that best was achieved.
--
-- Spawn rules:
--   1. On join, if the player has a stored best + position, plant the flag
--      there. (Skipped for first-time players and for legacy data without
--      a saved position.)
--   2. On landing, spawn/move the flag ONLY if the new score beats the
--      stored best. Worse landings leave the flag alone -- the flag always
--      marks where the record was set, not where you most recently touched
--      down.
--
-- Only one flag ever exists: new spawns destroy the previous one.
-- Flag lives in workspace on this client only, so it's naturally private.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BestScore = require(ReplicatedStorage:WaitForChild("BestScore"))

local EventHub         = require(ReplicatedStorage:WaitForChild("EventHub"))
local showLandingScore = EventHub.showLandingScore
local template         = ReplicatedStorage:WaitForChild("LandingFlag")

-- Same detector the score + shine use, so the flag plants on the winning tier.
local LandingDetector = require(
	script.Parent
		:WaitForChild("LandingScoreClient")
		:WaitForChild("LandingScoring")
		:WaitForChild("LandingDetector")
)

local player = Players.LocalPlayer
local activeFlag = nil

-- ------------------------------------------------------------------ helpers
-- Raycast straight down from the character to find the ground. Returns
-- nil if the character isn't around (e.g. they died mid-firing).
local function getGroundPos(): Vector3?
	local character = player.Character
	if not character then return nil end

	-- Use the SAME detector as the score + shine, so the flag plants on the
	-- WINNING tier (e.g. Tier10 when feet straddle Tier9/Tier10) at that tier's
	-- exact surface height -- not under the body centre, which can sit over the
	-- lower tier.
	local hit = LandingDetector.detectBest(character)
	if hit then
		return hit.position
	end

	-- Fallback: detector found nothing (rare timing gap). Cast straight down
	-- from the root and snap XZ to the body so the pole sits underfoot.
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(
		root.Position + Vector3.new(0, 3, 0),
		Vector3.new(0, -50, 0),
		params
	)
	if result then
		return Vector3.new(root.Position.X, result.Position.Y, root.Position.Z)
	end
	return root.Position - Vector3.new(0, 3, 0)
end

-- Move `model` so its Pole's XZ sits at groundPos and its lowest point sits
-- at groundPos.Y. TranslateBy (not PivotTo) so we don't disturb welds or
-- inherit rotations from setting a PrimaryPart.
local function positionFlag(model, groundPos)
	local pole = model:FindFirstChild("Pole")
	local modelCF, modelSize = model:GetBoundingBox()
	local modelBottomY = modelCF.Position.Y - modelSize.Y / 2
	local refX = pole and pole.Position.X or modelCF.Position.X
	local refZ = pole and pole.Position.Z or modelCF.Position.Z
	model:TranslateBy(Vector3.new(
		groundPos.X - refX,
		groundPos.Y - modelBottomY,
		groundPos.Z - refZ
	))
end

-- Fill in the SurfaceGui score readout.
local function setScoreText(model, score: number)
	local label = model:FindFirstChild("ScoreText", true)
	if label and label:IsA("TextLabel") then
		label.Text = "BEST: " .. tostring(score)
	end
end

-- ------------------------------------------------------------------ spawn
local function spawnFlag(groundPos: Vector3, scoreToDisplay: number)
	if activeFlag then
		activeFlag:Destroy()
		activeFlag = nil
	end

	local model = template:Clone()
	model.Name = "LandingFlag_" .. player.UserId

	positionFlag(model, groundPos)
	setScoreText(model, scoreToDisplay)

	model.Parent = workspace
	activeFlag = model
end

-- ------------------------------------------------------------------ initial spawn
-- Try to place the join-time flag. Runs on both attribute listeners to
-- handle replication ordering. Latches itself only after a real spawn
-- or after we've confirmed best>0 without position (caller handles).
--
-- Reads live attributes (not a cache) so we're immune to cross-listener
-- ordering issues during initial replication of the two attributes.
local spawnedInitial = false

local function tryInitialSpawn()
	if spawnedInitial then return end

	-- Profile hasn't finished loading server-side yet.
	if player:GetAttribute("BestScore") == nil then return end

	local best = BestScore.get()
	if best <= 0 then
		-- First-time player, no record. Don't latch -- a record could come
		-- in later via the landing handler (which spawns directly).
		return
	end

	local pos = BestScore.getPosition()
	if not pos then
		-- Have a score but no saved position (legacy data). Leave unlatched
		-- in case position arrives on a later attribute update.
		return
	end

	spawnedInitial = true
	spawnFlag(pos, best)
end

tryInitialSpawn()
player:GetAttributeChangedSignal("BestScore"):Connect(tryInitialSpawn)
player:GetAttributeChangedSignal("BestScorePos"):Connect(tryInitialSpawn)

-- ------------------------------------------------------------------ listen
showLandingScore.Event:Connect(function(score)
	-- Only new bests get a flag. Worse landings leave the marker where
	-- the record was set.
	if score <= BestScore.get() then return end

	local landingPos = getGroundPos()
	if not landingPos then return end

	-- Records the new best (optimistically + to server) and plants the flag
	-- at this exact spot.
	BestScore.record(score, landingPos)
	spawnFlag(landingPos, score)
end)

