--[[
	BusService (ServerScriptService)
	Attaches a ProximityPrompt to the Bus model inside the active map.
	When triggered, opens the WorldGui on the client.
	Listens for TravelRequest to teleport the player.
]]

local Players            = game:GetService("Players")
local TeleportService    = game:GetService("TeleportService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")

local EventHub    = require(ReplicatedStorage:WaitForChild("EventHub"))
local WorldConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("WorldConfig"))

local ServerScriptService  = game:GetService("ServerScriptService")
local WorldUnlockService   = require(ServerScriptService.Data.WorldUnlockService)

local PROMPT_TEXT          = "World Map"
local PROMPT_HOLD_DURATION = 0
local PROMPT_DISTANCE      = 15
local COOLDOWN             = 3

local cooldowns: { [Player]: boolean } = {}

-- Build a quick lookup of valid placeIds from WorldConfig
local validPlaces = {}
for _, entry in ipairs(WorldConfig) do
	validPlaces[entry.placeId] = true
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function getAnchorPart(model: Model): BasePart?
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			return desc
		end
	end
	return nil
end

local function setupBus(busModel: Model)
	if busModel:FindFirstChild("__BusPrompt") then return end

	local anchorPart = getAnchorPart(busModel)
	if not anchorPart then
		warn("[BusService] Bus model has no BasePart — cannot attach prompt.")
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name                  = "__BusPrompt"
	prompt.ActionText            = PROMPT_TEXT
	prompt.ObjectText            = "Travel"
	prompt.HoldDuration          = PROMPT_HOLD_DURATION
	prompt.MaxActivationDistance  = PROMPT_DISTANCE
	prompt.RequiresLineOfSight   = false
	prompt.Parent                = anchorPart

	prompt.Triggered:Connect(function(player: Player)
		-- Open the WorldGui on the client
		EventHub.OpenWorldGui:FireClient(player)
		print("[BusService] Opened WorldGui for", player.Name)
	end)

	print("[BusService] Prompt attached to Bus in", busModel:GetFullName())
end

---------------------------------------------------------------------------
-- Watch for the active map and find the Bus inside it
---------------------------------------------------------------------------
local function onActiveMapLoaded(mapRoot: Folder)
	local bus = mapRoot:FindFirstChild("Bus")
	if bus and bus:IsA("Model") then
		setupBus(bus)
	else
		for _, desc in ipairs(mapRoot:GetDescendants()) do
			if desc.Name == "Bus" and desc:IsA("Model") then
				setupBus(desc)
				break
			end
		end
	end
end

local existing = workspace:FindFirstChild("__ActiveMap")
if existing then
	onActiveMapLoaded(existing)
end

workspace.ChildAdded:Connect(function(child)
	if child.Name == "__ActiveMap" then
		onActiveMapLoaded(child)
	end
end)

---------------------------------------------------------------------------
-- Handle TravelRequest from clients
---------------------------------------------------------------------------
EventHub.TravelRequest.OnServerEvent:Connect(function(player: Player, placeId: number)
	-- Validate
	if typeof(placeId) ~= "number" then return end
	if not validPlaces[placeId] then
		warn("[BusService] Invalid placeId from", player.Name, ":", placeId)
		return
	end

	-- Unlock gate (server-side security — client UI is just convenience)
	if not WorldUnlockService.IsUnlocked(player, placeId) then
		warn("[BusService] Player", player.Name, "tried to travel to locked world", placeId)
		return
	end

	-- Cooldown
	if cooldowns[player] then return end
	cooldowns[player] = true

	print("[BusService] Teleporting", player.Name, "to place", placeId)

	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ fromBus = true })
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(placeId, { player }, options)
	end)

	if not ok then
		warn("[BusService] Teleport failed for", player.Name, ":", err)
	end

	task.delay(COOLDOWN, function()
		cooldowns[player] = nil
	end)
end)

---------------------------------------------------------------------------
-- Cleanup
---------------------------------------------------------------------------
Players.PlayerRemoving:Connect(function(player)
	cooldowns[player] = nil
end)

print("[BusService] Ready")
