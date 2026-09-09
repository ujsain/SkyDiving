local CollectionService = game:GetService("CollectionService")
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GliderController   = require(script.Parent:WaitForChild("GliderController"))
local SkydiveController  = require(script.Parent.Parent:WaitForChild("SkyDive"):WaitForChild("SkydiveController"))

local player         = Players.LocalPlayer
local GLIDER_TAG     = "Glider"
local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedGliding = EventHub.playerStartedGliding
local playerLanded = EventHub.playerLanded
local stateRemote = EventHub.PlayerStateChanged

local requestToolEquip = EventHub.RequestToolEquip

local function readConfig(tool)
	return {
		MaxFallSpeed    = tool:GetAttribute("MaxFallSpeed"),
		HorizontalSpeed = tool:GetAttribute("HorizontalSpeed"),
		HorizontalAccel = tool:GetAttribute("HorizontalAccel"),
		TiltAngle       = tool:GetAttribute("TiltAngle"),
		TiltAccel       = tool:GetAttribute("TiltAccel"),
		OpenPopVelocity = tool:GetAttribute("OpenPopVelocity"),
		WindResistance  = tool:GetAttribute("WindResistance"),
	}
end

local function isAirborne(humanoid)
	return humanoid:GetState() == Enum.HumanoidStateType.Freefall
		or humanoid.FloorMaterial == Enum.Material.Air
end

local RAY_DISTANCE = 6
local function isRealGround(character)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return false end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludeList = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(excludeList, p.Character)
		end
	end
	for _, ring in ipairs(CollectionService:GetTagged("Ring")) do
		table.insert(excludeList, ring)
	end
	params.FilterDescendantsInstances = excludeList

	local result = workspace:Raycast(root.Position, Vector3.new(0, -RAY_DISTANCE, 0), params)
	if not result then return false end
	return result.Instance.CanCollide or result.Instance:FindFirstAncestor("TeleportPoint") ~= nil
end

local function loadGlideAnim(tool, character)
	local animId = tool:GetAttribute("GlideAnimId")
	if not animId or animId == "" then return nil end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return nil end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local anim = Instance.new("Animation")
	anim.AnimationId = animId
	local track = animator:LoadAnimation(anim)
	anim:Destroy()

	track.Priority = Enum.AnimationPriority.Action4
	track.Looped   = true
	return track
end

local function stopAndDestroyTrack(track)
	if not track then return end
	track.Looped = false
	track:Stop()
	track:Destroy()
end

local bound = {}

local function belongsToAnotherPlayer(tool)
	local model = tool:FindFirstAncestorWhichIsA("Model")
	while model do
		local owner = Players:GetPlayerFromCharacter(model)
		if owner then
			return owner ~= player
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return false
end

local function bindTool(tool)
	if bound[tool] then return end
	if tool:IsDescendantOf(GLIDERS_FOLDER) then return end
	if not tool:IsA("Tool") then return end
	if belongsToAnotherPlayer(tool) then return end
	bound[tool] = true

	local stateConn
	local equipped       = false
	local unequipPending  = false
	local glideTrack      = nil
	local isOurs         = false

	local function cleanup()
		if not isOurs then return end
		equipped      = false
		unequipPending = false

		if stateConn then
			stateConn:Disconnect()
			stateConn = nil
		end

		GliderController.stop()

		stopAndDestroyTrack(glideTrack)
		glideTrack = nil

		local skydive = SkydiveController.getActive()
		if skydive then skydive:Resume() end
	end

	tool.Equipped:Connect(function()
		isOurs        = true
		equipped      = true
		unequipPending = false
		local character = player.Character
		if not character then return end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then return end

		local config = readConfig(tool)

		stopAndDestroyTrack(glideTrack)
		glideTrack = loadGlideAnim(tool, character)
		if glideTrack then
			glideTrack:Play()
		end

		local skydive = SkydiveController.getActive()
		if skydive then skydive:Suspend() end

		if isAirborne(humanoid) then
			GliderController.start(character, config)
			playerStartedGliding:Fire()
			stateRemote:FireServer("Gliding")
		end

		stateConn = humanoid.StateChanged:Connect(function(_, newState)
			if not equipped then return end
			if newState == Enum.HumanoidStateType.Freefall then
				GliderController.start(character, config)
			else
				if not isRealGround(character) then return end

				if unequipPending then return end
				unequipPending = true

				playerLanded:Fire()
				stateRemote:FireServer("Landed")
				requestToolEquip:FireServer("unequip", tool.Name)
			end
		end)
	end)

	tool.Unequipped:Connect(cleanup)

	tool.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			cleanup()
			bound[tool] = nil
		end
	end)
end

for _, tool in ipairs(CollectionService:GetTagged(GLIDER_TAG)) do
	bindTool(tool)
end
CollectionService:GetInstanceAddedSignal(GLIDER_TAG):Connect(bindTool)
