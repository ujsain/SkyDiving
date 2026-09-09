local Players = game:GetService("Players")
local player  = Players.LocalPlayer

local Arrow = require(script.Parent.Parent.Parent:WaitForChild("Utils"):WaitForChild("Arrow"))

local Beam = {}

local function getRootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") or nil
end

function Beam.show(target: Instance?)
	local hrp = getRootPart()
	if hrp and target then
		Arrow.Start(hrp, target)
	else
		Arrow.Stop()
	end
end

function Beam.hide()
	Arrow.Stop()
end

return Beam
