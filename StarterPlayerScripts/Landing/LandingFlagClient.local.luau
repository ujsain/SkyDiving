local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BestScore = require(ReplicatedStorage:WaitForChild("BestScore"))

local EventHub         = require(ReplicatedStorage:WaitForChild("EventHub"))
local showLandingScore = EventHub.showLandingScore
local template         = ReplicatedStorage:WaitForChild("LandingFlag")

local LandingDetector = require(
	script.Parent
		:WaitForChild("LandingScoreClient")
		:WaitForChild("LandingScoring")
		:WaitForChild("LandingDetector")
)

local player = Players.LocalPlayer
local activeFlag = nil

local function getGroundPos(): Vector3?
	local character = player.Character
	if not character then return nil end

	local hit = LandingDetector.detectBest(character)
	if hit then
		return hit.position
	end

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

local function setScoreText(model, score: number)
	local label = model:FindFirstChild("ScoreText", true)
	if label and label:IsA("TextLabel") then
		label.Text = "BEST: " .. tostring(score)
	end
end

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

local spawnedInitial = false

local function tryInitialSpawn()
	if spawnedInitial then return end

	if player:GetAttribute("BestScore") == nil then return end

	local best = BestScore.get()
	if best <= 0 then
		return
	end

	local pos = BestScore.getPosition()
	if not pos then
		return
	end

	spawnedInitial = true
	spawnFlag(pos, best)
end

tryInitialSpawn()
player:GetAttributeChangedSignal("BestScore"):Connect(tryInitialSpawn)
player:GetAttributeChangedSignal("BestScorePos"):Connect(tryInitialSpawn)

showLandingScore.Event:Connect(function(score)
	if score <= BestScore.get() then return end

	local landingPos = getGroundPos()
	if not landingPos then return end

	BestScore.record(score, landingPos)
	spawnFlag(landingPos, score)
end)
