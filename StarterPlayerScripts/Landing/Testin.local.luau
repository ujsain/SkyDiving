local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local LandingDetector = require(
	script.Parent
		:WaitForChild("LandingScoreClient")
		:WaitForChild("LandingScoring")
		:WaitForChild("LandingDetector")
)

local player = Players.LocalPlayer

local lastPart: BasePart? = nil

RunService.Heartbeat:Connect(function()
	local character = player.Character
	if not character then return end

	local hit = LandingDetector.detect(character)
	local part = hit and hit.part or nil

	if hit then
		local score = hit.part:GetAttribute("Score")
		if score then
			print(string.format("[Testin] Below: %s  (Score = %s, foot = %s)", hit.part:GetFullName(), tostring(score), hit.foot))
		else
			print(string.format("[Testin] Below: %s  (no Score attribute, foot = %s)", hit.part:GetFullName(), hit.foot))
		end
	else
		print("[Testin] Below: nothing")
	end
end)
