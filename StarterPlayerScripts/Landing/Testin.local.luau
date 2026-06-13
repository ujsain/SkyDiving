-- Testin
-- Quick debug harness for LandingDetector.
-- Every Heartbeat, blockcasts down from the player's feet (via the shared
-- LandingDetector) and prints whatever Part is below -- but ONLY when the
-- result changes, so the output log doesn't get spammed every frame.

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

-- Carry the same detector the real scoring uses.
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

	-- Only log on change, so the output log doesn't get spammed every frame.
--	if part == lastPart then return end
	--lastPart = part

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