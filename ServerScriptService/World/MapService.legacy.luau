local Players            = game:GetService("Players")
local ServerStorage      = game:GetService("ServerStorage")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local Lighting           = game:GetService("Lighting")

local EventHub      = require(ReplicatedStorage:WaitForChild("EventHub"))
local MapChanged    = EventHub.MapChanged
local CutsceneFade  = EventHub.CutsceneFade

local MapsFolder = ServerStorage:WaitForChild("Maps")

local activeMapName = nil
local activeSettings = nil

local defaultSkyTemplate = nil
do
	local existing = Lighting:FindFirstChildOfClass("Sky")
	if existing then
		defaultSkyTemplate = existing:Clone()
	end
end

local function readSettings(mapFolder)
	local settingsMod = mapFolder:FindFirstChild("MapSettings")
	if settingsMod and settingsMod:IsA("ModuleScript") then
		local ok, result = pcall(require, settingsMod)
		if ok and type(result) == "table" then
			return result
		else
			warn("[MapService] Failed to require MapSettings for " .. mapFolder.Name .. ": " .. tostring(result))
		end
	end
	return {}
end

local function clearActiveMap()
	local existing = workspace:FindFirstChild("__ActiveMap")
	if existing then
		existing:Destroy()
	end
	workspace.Terrain:Clear()
end

local function loadTerrain(mapFolder)
	local terrainRegion = mapFolder:FindFirstChild("Terrain")
	if terrainRegion and terrainRegion:IsA("TerrainRegion") then
		local corner = Vector3int16.new(-32000, -32000, -32000)
		workspace.Terrain:PasteRegion(terrainRegion, corner, true)
	end
end

local function spawnMap(mapFolder)
	local content = mapFolder:FindFirstChild("Content")
	if not content then
		warn("[MapService] Map '" .. mapFolder.Name .. "' has no Content folder!")
		return nil
	end

	local clone = content:Clone()
	clone.Name = "__ActiveMap"
	clone.Parent = workspace
	return clone
end

local function applySky(mapFolder)
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Sky") then
			child:Destroy()
		end
	end

	local mapSky = mapFolder:FindFirstChildOfClass("Sky")
	if mapSky then
		mapSky:Clone().Parent = Lighting
	elseif defaultSkyTemplate then
		defaultSkyTemplate:Clone().Parent = Lighting
	end
end

local function loadMap(mapName: string)
	local mapFolder = MapsFolder:FindFirstChild(mapName)
	if not mapFolder then
		warn("[MapService] Map '" .. mapName .. "' not found in ServerStorage.Maps!")
		return
	end

	clearActiveMap()

	activeSettings = readSettings(mapFolder)
	activeMapName  = mapName

	loadTerrain(mapFolder)

	local mapRoot = spawnMap(mapFolder)
	if not mapRoot then return end

	applySky(mapFolder)

	MapChanged:FireAllClients(activeMapName, activeSettings)

	workspace:SetAttribute("ActiveMapName", mapName)

	print("[MapService] Loaded map: " .. mapName)
end

Players.PlayerAdded:Connect(function(player)
	if activeMapName and activeSettings then
		task.defer(function()
			MapChanged:FireClient(player, activeMapName, activeSettings)
		end)
	end
end)

local function getDefaultMap(): string
	for _, child in ipairs(MapsFolder:GetChildren()) do
		if child:IsA("Folder") and child:FindFirstChild("Content") then
			return child.Name
		end
	end
	return "Map1"
end

local function getMapForPlace(): string
	local placeId = game.PlaceId

	if placeId == 90298820793955 then
		return "Map1"
	elseif placeId == 110028841685949 then
		return "Map2"
	elseif placeId == 124091042352804 then
		return "Map3"
	else
		warn("[MapService] Unknown PlaceId: " .. placeId .. " — falling back to Map1")
		return "Map1"
	end
end

loadMap(getMapForPlace())
