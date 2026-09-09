local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local player = Players.LocalPlayer
assert(player, "BestScore must be required from the client")

local BestScore = {}

function BestScore.get(): number
	local s = player:GetAttribute("BestScore")
	return (typeof(s) == "number") and s or 0
end

function BestScore.getPosition(): Vector3?
	local p = player:GetAttribute("BestScorePos")
	if typeof(p) ~= "Vector3" then return nil end
	if p.X == 0 and p.Y == 0 and p.Z == 0 then return nil end
	return p
end

function BestScore.record(score: number, position: Vector3)
	if typeof(score) ~= "number" or score ~= score then return end
	if typeof(position) ~= "Vector3" then return end

	if score > BestScore.get() then
		player:SetAttribute("BestScorePos", position)
		player:SetAttribute("BestScore", score)
	end

	EventHub.RecordScore:FireServer(score, position)
end

function BestScore.onChanged(callback: (number, Vector3?) -> ()): RBXScriptConnection
	return player:GetAttributeChangedSignal("BestScore"):Connect(function()
		callback(BestScore.get(), BestScore.getPosition())
	end)
end

return BestScore
