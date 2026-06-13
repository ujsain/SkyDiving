--[[
	Beam (TutorialV2.Shared.Beam)

	The dumb arrow. Knows NOTHING about planes, shops, eggs, etc. -- it just
	draws a beam from one thing to another and hides it. Wraps Utils.Arrow.

	Each tutorial module resolves its OWN target (the plane, the shop, an egg)
	and hands the resolved part/model here. This replaces the old ArrowBehavior
	whose targetResolvers table had to grow for every new tutorial.

	API:
	  Beam.show(targetInstance)   -- draw from the local player's HRP to target
	  Beam.hide()                 -- stop any beam, cancel pending async shows

	The origin (player HumanoidRootPart) is re-resolved on every show(), so a
	caller handles respawns simply by calling show() again.
]]--

local Players = game:GetService("Players")
local player  = Players.LocalPlayer

local Arrow = require(script.Parent.Parent.Parent:WaitForChild("Utils"):WaitForChild("Arrow"))

local Beam = {}

local function getRootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") or nil
end

--- Draw a beam from the player to `target` (a BasePart or Model). No-op if
--- either end is missing.
function Beam.show(target: Instance?)
	local hrp = getRootPart()
	if hrp and target then
		Arrow.Start(hrp, target)
	else
		Arrow.Stop()
	end
end

--- Hide any active beam.
function Beam.hide()
	Arrow.Stop()
end

return Beam
