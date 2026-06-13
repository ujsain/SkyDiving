-- BestScore (client)
-- Thin helper around the server-owned BestScore / BestScorePos attributes.
-- Server is authoritative; attributes auto-replicate; this module just
-- reads them live. No local cache -- caching plus multiple independent
-- listeners on the same attribute creates races where readers saw stale
-- values during the first replication of both attributes, so we skip that
-- entirely.
--
-- Writes go through the RecordScore RemoteEvent. We also optimistically set
-- the attributes locally so immediate subsequent reads see the new best
-- without waiting for the server round-trip. The server's own SetAttribute
-- overwrites our optimistic value -- either confirming or correcting.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))

local player = Players.LocalPlayer
assert(player, "BestScore must be required from the client")

local BestScore = {}

-- Read the current best directly from the replicated attribute.
function BestScore.get(): number
	local s = player:GetAttribute("BestScore")
	return (typeof(s) == "number") and s or 0
end

-- Where the current best was achieved. Returns nil if no valid position is
-- stored yet. (0,0,0) is treated as "not set" -- it's the template default
-- and our landing zone is nowhere near world origin, so a legitimate stored
-- position can't be exactly (0,0,0).
function BestScore.getPosition(): Vector3?
	local p = player:GetAttribute("BestScorePos")
	if typeof(p) ~= "Vector3" then return nil end
	if p.X == 0 and p.Y == 0 and p.Z == 0 then return nil end
	return p
end

-- Submit a new score + position. Optimistically updates local attributes
-- so readers see the new best immediately, then fires to the server.
function BestScore.record(score: number, position: Vector3)
	if typeof(score) ~= "number" or score ~= score then return end
	if typeof(position) ~= "Vector3" then return end

	if score > BestScore.get() then
		-- Local SetAttribute doesn't replicate to server, and the server's
		-- own push will overwrite this when it confirms. Harmless to do
		-- and makes "read-immediately-after-record" work.
		player:SetAttribute("BestScorePos", position)
		player:SetAttribute("BestScore", score)
	end

	EventHub.RecordScore:FireServer(score, position)
end

-- Subscribe to best-score changes (driven by server pushes). Returns the
-- connection so callers can disconnect.
function BestScore.onChanged(callback: (number, Vector3?) -> ()): RBXScriptConnection
	return player:GetAttributeChangedSignal("BestScore"):Connect(function()
		callback(BestScore.get(), BestScore.getPosition())
	end)
end

return BestScore

