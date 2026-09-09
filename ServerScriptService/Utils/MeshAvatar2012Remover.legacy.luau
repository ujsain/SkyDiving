local Players = game:GetService("Players")

local function fixCharacter(character)
	local humanoid = character:WaitForChild("Humanoid")

	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		task.wait(0.1)

		for _, child in character:GetDescendants() do
			if child:IsA("CharacterMesh") then
				child:Destroy()
			end
		end

		character.DescendantAdded:Connect(function(descendant)
			if descendant:IsA("CharacterMesh") then
				descendant:Destroy()
			end
		end)

	elseif humanoid.RigType == Enum.HumanoidRigType.R15 then
		local description = humanoid:GetAppliedDescription()

		description.LeftArm = 0
		description.RightArm = 0
		description.LeftLeg = 0
		description.RightLeg = 0
		description.Torso = 0
		description.Head = 0

		description.HeightScale = 1
		description.WidthScale = 1
		description.DepthScale = 1
		description.HeadScale = 1
		description.ProportionScale = 0
		description.BodyTypeScale = 0

		humanoid:ApplyDescription(description)
	end
end

local function onPlayerAdded(player)
	player.CharacterAppearanceLoaded:Connect(fixCharacter)

	if player.Character then
		fixCharacter(player.Character)
	end
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
