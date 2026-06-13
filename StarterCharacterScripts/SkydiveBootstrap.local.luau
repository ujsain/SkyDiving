-- SkydiveBootstrap
-- Wires the local character to SkydiveController.
-- Fall is started MANUALLY by the PlaneThrewPlayer remote event,
-- NOT by velocity-based auto trigger.

local RunService       = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Players           = game:GetService("Players")
local player            = Players.LocalPlayer
local SkydiveController = require(player.PlayerScripts:WaitForChild("SkyDive"):WaitForChild("SkydiveController"))

local EventHub          = require(ReplicatedStorage:WaitForChild("EventHub"))
local planeThrewPlayer  = EventHub.PlaneThrewPlayer
local playerLanded      = EventHub.playerLanded
local stateRemote       = EventHub.PlayerStateChanged

local character  = script.Parent
local controller = SkydiveController.new(character)

-- Listen for the server to tell us the plane threw us out
planeThrewPlayer.OnClientEvent:Connect(function()
	controller:StartFall()
	stateRemote:FireServer("Skydiving")
end)

-- Landing detector: FloorMaterial is a fast early-out, then a downward
-- raycast confirms real solid ground (ignoring players and rings).
local CollectionService = game:GetService("CollectionService")
local humanoid = character:WaitForChild("Humanoid")
local rootPart = character:WaitForChild("HumanoidRootPart")

local RAY_DISTANCE = 6 -- studs downward; slightly more than half the character height

local function isRealGround()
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

	local result = workspace:Raycast(rootPart.Position, Vector3.new(0, -RAY_DISTANCE, 0), params)
	if not result then return false end
	return result.Instance.CanCollide or result.Instance:FindFirstAncestor("TeleportPoint") ~= nil
end

local landingConn = RunService.Heartbeat:Connect(function()
	if not controller:IsFalling() then return end
	if controller:IsSuspended() then return end
	if not rootPart.Parent then return end

	-- Fast check: if humanoid says we're in air, skip the raycast
	if humanoid.FloorMaterial == Enum.Material.Air then return end

	-- Humanoid thinks we landed — verify with raycast
	if isRealGround() then
		controller:StopFall()
		playerLanded:Fire()
		stateRemote:FireServer("Landed")
	end
end)

character.AncestryChanged:Connect(function(_, parent)
	if parent == nil then
		landingConn:Disconnect()
		controller:Destroy()
	end
end)
