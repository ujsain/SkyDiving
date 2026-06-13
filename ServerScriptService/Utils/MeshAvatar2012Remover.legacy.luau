local Players = game:GetService("Players")

local function fixCharacter(character)
	local humanoid = character:WaitForChild("Humanoid")

	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		-- R6 fix: delete CharacterMesh overlays so it's fully blocky
		task.wait(0.1) -- small delay so meshes have time to load in

		for _, child in character:GetDescendants() do
			if child:IsA("CharacterMesh") then
				child:Destroy()
			end
		end

		-- catch any CharacterMesh added later (accessories, late-loading parts)
		character.DescendantAdded:Connect(function(descendant)
			if descendant:IsA("CharacterMesh") then
				descendant:Destroy()
			end
		end)

	elseif humanoid.RigType == Enum.HumanoidRigType.R15 then
		-- R15 fix: clear body package mesh IDs to get default blocky parts
		local description = humanoid:GetAppliedDescription()

		description.LeftArm = 0
		description.RightArm = 0
		description.LeftLeg = 0
		description.RightLeg = 0
		description.Torso = 0
		description.Head = 0

		-- normalize proportions so hands/feet aren't oversized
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

	-- if the character already exists when this script connects, fix it now
	if player.Character then
		fixCharacter(player.Character)
	end
end

-- handle players already in the game (important for Studio testing)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)