local Players           = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Debris            = game:GetService("Debris")

local LandingDetector = {}

export type LandingHit = {
	part: BasePart,
	position: Vector3,
	foot: string,
}

LandingDetector.RAY_DISTANCE    = 20
LandingDetector.FOOT_RISE       = 0.5
LandingDetector.FOOT_SWEEP      = 1.5
LandingDetector.PROBE_THICKNESS = 0.2

LandingDetector.DEBUG     = false
LandingDetector.DEBUG_TTL = 0.1

LandingDetector.SETTLE_TIME = 0.12

local function scoreOf(part: BasePart?): number
	if not part then return -1 end
	local s = part:GetAttribute("Score")
	return (typeof(s) == "number") and s or -1
end

local function toHit(result: RaycastResult, foot: string): LandingHit
	return { part = result.Instance, position = result.Position, foot = foot }
end

local function blockcastFoot(foot: BasePart, params: RaycastParams): RaycastResult?
	local startCFrame = foot.CFrame * CFrame.new(0, LandingDetector.FOOT_RISE, 0)
	local direction   = Vector3.new(0, -LandingDetector.FOOT_SWEEP, 0)

	return workspace:Blockcast(startCFrame, foot.Size, direction, params)
end

local function overlapFrom(params: RaycastParams): OverlapParams
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = params.FilterDescendantsInstances
	return op
end

local function footYawCFrame(foot: BasePart): CFrame
	local flatLook = foot.CFrame.LookVector * Vector3.new(1, 0, 1)
	if flatLook.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.lookAlong(Vector3.zero, flatLook.Unit).Rotation
end

local function footHit(foot: BasePart, footName: string, params: RaycastParams): LandingHit?
	local result = blockcastFoot(foot, params)
	if not result or not result.Instance then return nil end

	local bestPart  = result.Instance
	local bestScore = scoreOf(bestPart)

	local probe = Instance.new("Part")
	probe.Anchored     = true
	probe.CanCollide   = false
	probe.CanQuery     = false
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

local function raycastRoot(character: Model, params: RaycastParams): LandingHit?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end

	local direction = Vector3.new(0, -LandingDetector.RAY_DISTANCE, 0)
	local result = workspace:Raycast(root.Position, direction, params)
	if not result or not result.Instance then return nil end
	return toHit(result, "Root")
end

function LandingDetector.detect(character: Model): LandingHit?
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

	if not (leftFoot and rightFoot) then
		return raycastRoot(character, params)
	end

	local leftHit  = footHit(leftFoot,  "Left",  params)
	local rightHit = footHit(rightFoot, "Right", params)

	if not leftHit and not rightHit then
		return raycastRoot(character, params)
	end

	if not leftHit  then return rightHit end
	if not rightHit then return leftHit  end

	if scoreOf(rightHit.part) > scoreOf(leftHit.part) then
		return rightHit
	end
	return leftHit
end

function LandingDetector.detectBest(character: Model, duration: number?): LandingHit?
	duration = duration or LandingDetector.SETTLE_TIME

	local best: LandingHit? = LandingDetector.detect(character)
	local deadline = os.clock() + duration

	while os.clock() < deadline do
		task.wait()
		if not character.Parent then break end
		local hit = LandingDetector.detect(character)
		if hit and (not best or scoreOf(hit.part) > scoreOf(best.part)) then
			best = hit
		end
	end

	return best
end

return LandingDetector
