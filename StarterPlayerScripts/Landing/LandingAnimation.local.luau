local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EventHub         = require(ReplicatedStorage:WaitForChild("EventHub"))
local showLandingScore = EventHub.showLandingScore
local player           = Players.LocalPlayer
local YIPEE_ANIM_ID  = "rbxassetid://105829483219579"
local FAILED_ANIM_ID = "rbxassetid://76029333243473"

local playerScripts = player:WaitForChild("PlayerScripts")
local PlayerModule  = require(playerScripts:WaitForChild("PlayerModule"))
local controls      = PlayerModule:GetControls()

local function playLandingAnimation(humanoid, animId)
	if not humanoid then return end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then return end
	local anim = Instance.new("Animation")
	anim.AnimationId = animId
	local track = animator:LoadAnimation(anim)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false

	controls:Disable()
	track.Stopped:Connect(function()
		controls:Enable()
	end)
	track:Play()
end

-- showLandingScore fires (score, label, color). score == 0 means missed/lost.
showLandingScore.Event:Connect(function(score)
	local character = player.Character
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	local animId = (score and score > 0) and YIPEE_ANIM_ID or FAILED_ANIM_ID
	playLandingAnimation(humanoid, animId)
end)