-- LandingDetector
-- Detects what the player landed on by blockcasting straight down from each
-- foot, then returning whichever hit has the higher Score attribute.
--
-- Returns a LandingHit table { part, position, foot } so every consumer
-- (score, shine, flag) shares ONE answer:
--   * part     -- read its "Score" attribute for the tier
--   * position -- exact contact point on the winning tier (correct XZ + height)
--   * foot     -- "Left" / "Right" / "Root", whichever cast won
--
-- This resolves split-tier landings: if one foot is on Tier9 and the other
-- is on Tier10, the Tier10 (higher score) part wins -- and because we hand
-- back the winning foot's contact point, the flag plants on Tier10 too,
-- not under the body centre.
--
-- It ALSO resolves a within-foot straddle: when a SINGLE foot sits across two
-- side-by-side tiers, a plain blockcast only reports whichever the swept box
-- contacts first -- that's geometry order, not score. So after the blockcast we
-- spawn a thin probe part across the foot's footprint at the contact height and
-- run GetPartsInPart; if it also covers a HIGHER-scoring tier we upgrade to it.
-- We keep the blockcast's contact position and only correct WHICH part we read
-- "Score" from.
--
-- The probe is a REAL rotated part (matched to the foot's yaw) tested with
-- GetPartsInPart -- a PRECISE geometry test. This avoids two bugs the earlier
-- GetPartBoundsInBox approach had: (1) a world-axis-aligned box bleeding into
-- neighbouring tiers when the foot is turned, and (2) AABB inflation of a
-- rotated box reaching past its visible shape.
--
-- DEBUG: set LandingDetector.DEBUG = true to leave the probe part visible
-- (translucent green, rotated to the foot) so you can check size/alignment.
--
-- Falls back to a single HumanoidRootPart raycast for rigs that don't have
-- LeftFoot / RightFoot (e.g. R6), or when both feet rest above the podium.

local Players           = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Debris            = game:GetService("Debris")

local LandingDetector = {}

export type LandingHit = {
	part: BasePart,    -- the Part landed on (read its "Score" attribute)
	position: Vector3, -- exact world contact point on the winning tier
	foot: string,      -- "Left", "Right", or "Root" -- which cast won
}

LandingDetector.RAY_DISTANCE    = 20    -- studs downward (HumanoidRootPart fallback)
LandingDetector.FOOT_RISE       = 0.5   -- start the box this far above the foot so it isn't pre-intersecting
LandingDetector.FOOT_SWEEP      = 1.5   -- studs to sweep the box downward
LandingDetector.PROBE_THICKNESS = 0.2   -- thin probe slab to catch side-by-side tiers under one foot

LandingDetector.DEBUG     = false        -- set false to hide the probe part
LandingDetector.DEBUG_TTL = 0.1           -- seconds the debug probe lingers

LandingDetector.SETTLE_TIME = 0.12       -- seconds detectBest keeps sampling after first contact

--- Score of a part, treating "no Score attribute" as -1 so any real tier
--- always beats bare ground / a missing hit.
local function scoreOf(part: BasePart?): number
	if not part then return -1 end
	local s = part:GetAttribute("Score")
	return (typeof(s) == "number") and s or -1
end

--- Pack a RaycastResult into a LandingHit.
local function toHit(result: RaycastResult, foot: string): LandingHit
	return { part = result.Instance, position = result.Position, foot = foot }
end

--- Blockcast straight down from a single foot. Returns the raw RaycastResult
--- (so callers keep the contact Position), or nil if nothing was hit.
local function blockcastFoot(foot: BasePart, params: RaycastParams): RaycastResult?
	local startCFrame = foot.CFrame * CFrame.new(0, LandingDetector.FOOT_RISE, 0)
	local direction   = Vector3.new(0, -LandingDetector.FOOT_SWEEP, 0)

	return workspace:Blockcast(startCFrame, foot.Size, direction, params)
end

--- Build OverlapParams that share the raycast's exclude list (players, rings),
--- so the straddle probe ignores exactly what the blockcast ignored.
local function overlapFrom(params: RaycastParams): OverlapParams
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = params.FilterDescendantsInstances
	return op
end

--- Horizontal CFrame facing the same way as the foot (yaw only -- ignores any
--- pitch/roll so the slab stays level even when the foot is tilted on landing).
--- Falls back to identity if the foot is pointing dead-vertical.
local function footYawCFrame(foot: BasePart): CFrame
	local flatLook = foot.CFrame.LookVector * Vector3.new(1, 0, 1)
	if flatLook.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.lookAlong(Vector3.zero, flatLook.Unit).Rotation
end

--- Blockcast one foot, then run a rotated probe part across its footprint to
--- catch side-by-side tiers the cast ignored. If the probe also overlaps a
--- HIGHER-scoring tier at the same contact height (a straddle), upgrade to it.
--- Keeps the blockcast's contact position; only corrects which part we score.
--- Returns a LandingHit or nil if the foot's short sweep hit nothing.
local function footHit(foot: BasePart, footName: string, params: RaycastParams): LandingHit?
	local result = blockcastFoot(foot, params)
	if not result or not result.Instance then return nil end

	local bestPart  = result.Instance
	local bestScore = scoreOf(bestPart)

	-- Real probe part, ROTATED to match the foot's facing, positioned at the
	-- foot's XZ but at the blockcast's contact height. GetPartsInPart does a
	-- precise hull test on it -- no AABB inflation, no world-axis bleed.
	local probe = Instance.new("Part")
	probe.Anchored     = true
	probe.CanCollide   = false
	probe.CanQuery     = false   -- never interferes with other casts/overlaps
	probe.CanTouch     = false
	probe.Size         = Vector3.new(foot.Size.X, LandingDetector.PROBE_THICKNESS, foot.Size.Z)
	probe.CFrame       = CFrame.new(foot.Position.X, result.Position.Y, foot.Position.Z)
		* footYawCFrame(foot)
	probe.Transparency = LandingDetector.DEBUG and 0.5 or 1
	probe.Color        = Color3.fromRGB(0, 255, 0)
	probe.Material     = Enum.Material.Neon
	probe.Name         = "DEBUG_Probe"
	probe.Parent       = workspace

	for _, part in ipairs(workspace:GetPartsInPart(probe, overlapFrom(params))) do
		local s = scoreOf(part)
		if s > bestScore then
			bestPart, bestScore = part, s
		end
	end

	if LandingDetector.DEBUG then
		Debris:AddItem(probe, LandingDetector.DEBUG_TTL)
	else
		probe:Destroy()
	end

	return { part = bestPart, position = result.Position, foot = footName }
end

--- Fallback: single raycast down from the HumanoidRootPart (rigs without feet,
--- or when both feet rest above the podium). Returns a LandingHit, or nil.
local function raycastRoot(character: Model, params: RaycastParams): LandingHit?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end

	local direction = Vector3.new(0, -LandingDetector.RAY_DISTANCE, 0)
	local result = workspace:Raycast(root.Position, direction, params)
	if not result or not result.Instance then return nil end
	return toHit(result, "Root")
end

--- Detect what the character landed on.
--- Blockcasts down from BOTH feet (each straddle-corrected) and returns
--- whichever hit scores higher, as a LandingHit { part, position, foot }.
--- Returns nil if nothing was found.
function LandingDetector.detect(character: Model): LandingHit?
	-- Exclude EVERY player character (not just our own) and rings, so a glider
	-- that comes to rest on another player's HEAD still detects the podium tier
	-- BELOW that head -- matching GliderClient.isRealGround. Otherwise the cast
	-- hits the head (which has no Score attribute) and we wrongly score a MISS
	-- even when horizontally dead-centre.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	for _, ring in ipairs(CollectionService:GetTagged("Ring")) do
		table.insert(exclude, ring)
	end
	params.FilterDescendantsInstances = exclude

	local leftFoot  = character:FindFirstChild("LeftFoot")
	local rightFoot = character:FindFirstChild("RightFoot")

	-- No R15 feet -> fall back to the old root raycast.
	if not (leftFoot and rightFoot) then
		return raycastRoot(character, params)
	end

	-- footHit returns a finished, straddle-corrected LandingHit (or nil).
	local leftHit  = footHit(leftFoot,  "Left",  params)
	local rightHit = footHit(rightFoot, "Right", params)

	-- Neither foot's short sweep hit anything -- e.g. we came to rest on another
	-- player's head, so the feet sit several studs ABOVE the podium. Fall back to
	-- a long raycast from the root (players excluded) to find the real tier below.
	if not leftHit and not rightHit then
		return raycastRoot(character, params)
	end

	-- Only one foot found something: trivial case.
	if not leftHit  then return rightHit end
	if not rightHit then return leftHit  end

	-- Both feet hit: pick the higher-scoring tier (Tier10 beats Tier9).
	if scoreOf(rightHit.part) > scoreOf(leftHit.part) then
		return rightHit
	end
	return leftHit
end

--- Settle-window detect. Samples detect() across a short window after first
--- contact and keeps the HIGHEST-scoring hit. Fixes the rare mid-rotation
--- straddle where the single landing frame catches a foot over Tier9 even
--- though the player is actually coming to rest on Tier10: if the player
--- touched the higher tier on ANY sampled frame, that tier wins. Keeps the
--- winning frame's contact position, so the flag still plants on it.
---
--- Yields (~SETTLE_TIME). Safe only from event handlers -- which is every
--- current caller. Returns nil if nothing was found across the window.
function LandingDetector.detectBest(character: Model, duration: number?): LandingHit?
	duration = duration or LandingDetector.SETTLE_TIME

	local best: LandingHit? = LandingDetector.detect(character)
	local deadline = os.clock() + duration

	while os.clock() < deadline do
		task.wait()                              -- one frame
		if not character.Parent then break end   -- respawned / removed mid-window
		local hit = LandingDetector.detect(character)
		if hit and (not best or scoreOf(hit.part) > scoreOf(best.part)) then
			best = hit
		end
	end

	return best
end

return LandingDetector