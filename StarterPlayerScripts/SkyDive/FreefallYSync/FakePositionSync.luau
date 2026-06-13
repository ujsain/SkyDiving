local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local localPlayer = Players.LocalPlayer

local FakeSync = {}
local idSet = {}
local bound = false
local originalC0 = {}
local flaggedChars = {} -- chars currently tagged with FreefallFaked
local _diagT = 0 -- SKYDIAG throttle

local function getRootJoint(character)
	local lt = character:FindFirstChild("LowerTorso")
	if lt then return lt:FindFirstChild("Root") end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp then return hrp:FindFirstChild("RootJoint") end
	return nil
end

local function onRender()
	local myChar = localPlayer.Character
	if not myChar then return end
	local myHRP = myChar:FindFirstChild("HumanoidRootPart")
	if not myHRP then return end

	local myY = myHRP.Position.Y

	local logNow = (os.clock() - _diagT) >= 0.5 -- SKYDIAG
	if logNow then _diagT = os.clock() end

	for _, other in ipairs(Players:GetPlayers()) do
		if other == localPlayer then continue end
		if not idSet[other.UserId] then continue end

		local char = other.Character
		if not char then continue end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not hrp then continue end

		local joint = getRootJoint(char)
		if not joint then continue end

		if not originalC0[joint] then
			originalC0[joint] = joint.C0
		end

		local deltaY = myY - hrp.Position.Y
		-- deltaY is a WORLD-Y gap, but C0's position lives in HRP-local space.
		-- During freefall the HRP is pitched/rolled (SkydiveOrientation), so a
		-- raw local-Y push lands off-vertical. Rotate the world offset into the
		-- HRP's frame so the body always shifts true world-vertical.
		local localShift = hrp.CFrame:VectorToObjectSpace(Vector3.new(0, deltaY, 0))
		joint.C0 = originalC0[joint] + localShift

		-- Tell Pet_Follower to re-apply the same world-Y offset to this
		-- player's pets. Purely a flag; does not affect body rendering.
		if not flaggedChars[char] then
			char:SetAttribute("FreefallFaked", true)
			flaggedChars[char] = true
		end

		if logNow then -- SKYDIAG
			local bodyY = joint.Part1 and joint.Part1.Position.Y or -999
			print(string.format("[SKYDIAG][CLIENT:%s][FAKE] other=%s myY=%.2f theirHRP.Y=%.2f deltaY=%.2f hrpUpY=%.3f bodyY=%.2f", localPlayer.Name, other.Name, myY, hrp.Position.Y, deltaY, hrp.CFrame.UpVector.Y, bodyY))
		end
	end
end

function FakeSync.StartFaking(userIds)
	idSet = {}
	for _, id in ipairs(userIds) do
		idSet[id] = true
	end
	if not bound then
		RunService:BindToRenderStep("FakeSync", Enum.RenderPriority.Character.Value + 1, onRender)
		bound = true
	end
end

function FakeSync.StopFaking()
	for joint, c0 in pairs(originalC0) do
		if joint and joint.Parent then
			joint.C0 = c0
		end
	end
	originalC0 = {}

	-- Clear the pet-sync flag on every character we tagged.
	for char in pairs(flaggedChars) do
		if char and char.Parent then
			char:SetAttribute("FreefallFaked", nil)
		end
	end
	flaggedChars = {}

	if bound then
		RunService:UnbindFromRenderStep("FakeSync")
		bound = false
	end
	idSet = {}
end

localPlayer.CharacterAdded:Connect(function()
	FakeSync.StopFaking()
end)

return FakeSync