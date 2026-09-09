local Players           = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaneConfig  = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))
local SoundEffects = require(script.Parent.SoundEffects)

local player = Players.LocalPlayer

local TickSound   = "128081469217417"
local LaunchSound = "128081469217417"

local TAG            = PlaneConfig.TAG
local COUNTDOWN_ATTR = PlaneConfig.COUNTDOWN_ATTR
local STATE_ATTR     = PlaneConfig.PLANE_STATE_ATTR

task.spawn(function()
	SoundEffects.Preload({ TickSound, LaunchSound })
end)

local connected: { [Instance]: boolean } = {}

local function withinRange(plane: Instance): boolean
	local core = plane:FindFirstChild("Core", true)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not (core and core:IsA("BasePart") and hrp) then return false end

	local range = PlaneConfig.TRIGGER_RANGE
	local cfg = plane:FindFirstChild("Configuration")
	local tr = cfg and cfg:FindFirstChild("TriggerRange")
	if tr and tr:IsA("NumberValue") and tr.Value > 0 then
		range = tr.Value
	end

	return (hrp.Position - core.Position).Magnitude <= range
end

local function play(id: string, volume: number)
	if not id:match("^%d+$") then return end
	SoundEffects.Play(id, {volume = volume})
end

local function setupPlane(plane: Instance)
	if connected[plane] then return end
	connected[plane] = true

	plane:GetAttributeChangedSignal(COUNTDOWN_ATTR):Connect(function()
		if plane:GetAttribute(STATE_ATTR) ~= "Boarding" then return end
		if player:GetAttribute("NearLockedPlane") == plane.Name then return end
		if not withinRange(plane) then return end

		local v = plane:GetAttribute(COUNTDOWN_ATTR)
		if tonumber(v) then
			play(TickSound, 0.6)
		elseif v == "GO!" then
			play(LaunchSound, 0.8)
		end
	end)
end

for _, plane in CollectionService:GetTagged(TAG) do
	setupPlane(plane)
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(setupPlane)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(plane)
	connected[plane] = nil
end)
