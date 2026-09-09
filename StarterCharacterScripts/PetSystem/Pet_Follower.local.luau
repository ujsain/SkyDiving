local runService = game:GetService("RunService")
local Players = game:GetService("Players")
local localPlayer = Players.LocalPlayer
local _petDiagT = 0
local playerPets = workspace:WaitForChild("Player_Pets", 10)
if not playerPets then
	warn("[Pet_Follower] Player_Pets folder not found after 10s")
end
local circle = math.pi * 2

local function getPosition(angle, radius)
	local x = math.cos(angle) * radius
	local z = math.sin(angle) * radius
	return x, z
end

local function positionPets(character, folder, logNow)
	local children = folder:GetChildren()
	local count = #children
	if not character.PrimaryPart then return end

	local fakeY = 0
	local localChar = localPlayer.Character
	local localHRP = localChar and localChar:FindFirstChild("HumanoidRootPart")
	if localHRP and character ~= localChar and character:GetAttribute("FreefallFaked") then
		fakeY = localHRP.Position.Y - character.PrimaryPart.Position.Y
	end
	for i, pet in pairs(children) do
		if not pet.PrimaryPart then continue end
		local radius = 4 + count
		local angle = i * (circle / count)
		local x, z = getPosition(angle, radius)
		local _, characterSize = character:GetBoundingBox()
		local _, petSize = pet:GetBoundingBox()

		local sizeY = characterSize.Y
		if fakeY ~= 0 then
			sizeY = math.max(characterSize.Y - math.abs(fakeY), petSize.Y)
		end
		local offsetY = -sizeY/2 + petSize.Y/2
		local faceAngle = math.rad(pet:FindFirstChild("FaceAngle") and pet.FaceAngle.Value or 0)
		local targetPosition = (character.PrimaryPart.CFrame * CFrame.new(x, offsetY, z)).Position
			+ Vector3.new(0, fakeY, 0)
		local charPos = character.PrimaryPart.Position
		local targetCFrame = CFrame.lookAt(targetPosition, Vector3.new(charPos.X, targetPosition.Y, charPos.Z)) * CFrame.Angles(0, faceAngle, 0)

		if logNow and i == 1 then
		end

		pet:PivotTo(targetCFrame)
	end
end

runService.RenderStepped:Connect(function()
	local logNow = (os.clock() - _petDiagT) >= 0.5
	if logNow then _petDiagT = os.clock() end
	for _, PlrFolder in pairs(playerPets:GetChildren()) do
		local Player = game.Players:FindFirstChild(PlrFolder.Name)
		if Player then
			local character = Player.Character
			if character then
				positionPets(character, PlrFolder, logNow)
			end
		end
	end
end)
