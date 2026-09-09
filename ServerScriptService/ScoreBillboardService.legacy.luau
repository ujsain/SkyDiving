local Players           = game:GetService("Players")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local DISPLAY_TIME   = 3
local FADE_TIME      = 0.8
local FLOAT_STUDS    = 3
local BILLBOARD_NAME = "ScoreBillboard3D"

local VALID_SCORES = {}
for i = 0, 100, 10 do VALID_SCORES[i] = true end

local function createScoreBillboard(character, score, label, color)
	local head = character:FindFirstChild("Head")
	if not head then return end

	local old = head:FindFirstChild(BILLBOARD_NAME)
	if old then old:Destroy() end

	local billboard = Instance.new("BillboardGui")
	billboard.Name          = BILLBOARD_NAME
	billboard.Adornee       = head
	billboard.Size          = UDim2.new(8, 0, 3, 0)
	billboard.StudsOffset   = Vector3.new(0, 4, 0)
	billboard.AlwaysOnTop   = true
	billboard.MaxDistance   = 120
	billboard.Parent        = head

	local frame = Instance.new("Frame")
	frame.Name                 = "Container"
	frame.Size                 = UDim2.new(1, 0, 1, 0)
	frame.BackgroundTransparency = 1
	frame.Parent               = billboard

	local scoreLabel = Instance.new("TextLabel")
	scoreLabel.Name                 = "Score"
	scoreLabel.Size                 = UDim2.new(1, 0, 0.6, 0)
	scoreLabel.Position             = UDim2.new(0, 0, 0, 0)
	scoreLabel.BackgroundTransparency = 1
	scoreLabel.Font                 = Enum.Font.GothamBold
	scoreLabel.TextScaled           = true
	scoreLabel.Text                 = tostring(score)
	scoreLabel.TextColor3           = color
	scoreLabel.TextStrokeTransparency = 0.2
	scoreLabel.TextStrokeColor3     = Color3.new(0, 0, 0)
	scoreLabel.Parent               = frame

	local tierLabel = Instance.new("TextLabel")
	tierLabel.Name                 = "Label"
	tierLabel.Size                 = UDim2.new(1, 0, 0.4, 0)
	tierLabel.Position             = UDim2.new(0, 0, 0.55, 0)
	tierLabel.BackgroundTransparency = 1
	tierLabel.Font                 = Enum.Font.GothamMedium
	tierLabel.TextScaled           = true
	tierLabel.Text                 = label
	tierLabel.TextColor3           = Color3.fromRGB(255, 255, 255)
	tierLabel.TextStrokeTransparency = 0.3
	tierLabel.TextStrokeColor3     = Color3.new(0, 0, 0)
	tierLabel.Parent               = frame

	task.spawn(function()
		task.wait(DISPLAY_TIME)

		if not billboard.Parent then return end

		local startOffset = billboard.StudsOffset
		local endOffset   = startOffset + Vector3.new(0, FLOAT_STUDS, 0)

		local floatTween = TweenService:Create(
			billboard,
			TweenInfo.new(FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ StudsOffset = endOffset }
		)

		local fadeTweenScore = TweenService:Create(
			scoreLabel,
			TweenInfo.new(FADE_TIME),
			{ TextTransparency = 1, TextStrokeTransparency = 1 }
		)
		local fadeTweenLabel = TweenService:Create(
			tierLabel,
			TweenInfo.new(FADE_TIME),
			{ TextTransparency = 1, TextStrokeTransparency = 1 }
		)

		floatTween:Play()
		fadeTweenScore:Play()
		fadeTweenLabel:Play()

		floatTween.Completed:Wait()
		billboard:Destroy()
	end)
end

local lastFire = {}
local RATE_LIMIT = 2

EventHub.BroadcastScore.OnServerEvent:Connect(function(player, score, label, colorArr)
	if typeof(score) ~= "number" then return end
	if not VALID_SCORES[score] then return end
	if typeof(label) ~= "string" then return end
	if typeof(colorArr) ~= "table" or #colorArr < 3 then return end
	if #label > 30 then return end

	local now = tick()
	if lastFire[player] and (now - lastFire[player]) < RATE_LIMIT then return end
	lastFire[player] = now

	local color = Color3.new(
		math.clamp(colorArr[1], 0, 1),
		math.clamp(colorArr[2], 0, 1),
		math.clamp(colorArr[3], 0, 1)
	)

	local character = player.Character
	if not character then return end

	createScoreBillboard(character, score, label, color)
end)

Players.PlayerRemoving:Connect(function(player)
	lastFire[player] = nil
end)
