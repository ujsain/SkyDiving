--[[
	MapService (ServerScriptService)
	Loads map content + terrain from ServerStorage.Maps into Workspace at game start.
	Sends the map's settings to all clients via MapChanged RemoteEvent.

	Map folder structure in ServerStorage.Maps:
		Maps/
			Map1/
				Content      (Folder — cloned into Workspace as __ActiveMap)
				Terrain      (TerrainRegion — pasted into Workspace.Terrain)
				MapSettings  (ModuleScript — per-map config)

	Future:
		- Call loadMap("Map2") to hot-swap at runtime
		- Add voting / timer logic to pick maps automatically
]]

local Players            = game:GetService("Players")
local ServerStorage      = game:GetService("ServerStorage")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local Lighting           = game:GetService("Lighting")

local EventHub      = require(ReplicatedStorage:WaitForChild("EventHub"))
local MapChanged    = EventHub.MapChanged
local CutsceneFade  = EventHub.CutsceneFade

local MapsFolder = ServerStorage:WaitForChild("Maps")

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local activeMapName = nil
local activeSettings = nil

-- Capture the sky authored in Lighting at startup as the default fallback.
-- We keep a pristine in-memory clone so it survives every map swap.
local defaultSkyTemplate = nil
do
	local existing = Lighting:FindFirstChildOfClass("Sky")
	if existing then
		defaultSkyTemplate = existing:Clone()
	end
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
--- Reads the MapSettings module from a map folder. Returns an empty table
--- if the module is missing.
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

--- Destroys the current active map and clears terrain.
local function clearActiveMap()
	local existing = workspace:FindFirstChild("__ActiveMap")
	if existing then
		existing:Destroy()
	end
	workspace.Terrain:Clear()
end

--- Pastes a map's terrain into workspace.
local function loadTerrain(mapFolder)
	local terrainRegion = mapFolder:FindFirstChild("Terrain")
	if terrainRegion and terrainRegion:IsA("TerrainRegion") then
		local corner = Vector3int16.new(-32000, -32000, -32000)
		workspace.Terrain:PasteRegion(terrainRegion, corner, true)
	end
end

--- Clones a map's Content folder into workspace as __ActiveMap.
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

--- Applies the right sky for a map. Each map folder may contain its own Sky
--- child; if it does, that sky is used. Otherwise the default sky captured
--- at startup is restored. Sky lives in Lighting, so this replicates to all
--- clients automatically (including late joiners) with no client code.
local function applySky(mapFolder)
	-- Remove whatever sky is currently in Lighting (only one renders at a time)
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Sky") then
			child:Destroy()
		end
	end

	-- Prefer the map's own sky, else fall back to the default
	local mapSky = mapFolder:FindFirstChildOfClass("Sky")
	if mapSky then
		mapSky:Clone().Parent = Lighting
	elseif defaultSkyTemplate then
		defaultSkyTemplate:Clone().Parent = Lighting
	end
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------
--- Loads a map by name. Destroys any existing map first.
local function loadMap(mapName: string)
	local mapFolder = MapsFolder:FindFirstChild(mapName)
	if not mapFolder then
		warn("[MapService] Map '" .. mapName .. "' not found in ServerStorage.Maps!")
		return
	end

	-- 1) Clear old map + terrain
	clearActiveMap()

	-- 2) Read settings
	activeSettings = readSettings(mapFolder)
	activeMapName  = mapName

	-- 3) Paste terrain
	loadTerrain(mapFolder)

	-- 4) Clone content into workspace
	local mapRoot = spawnMap(mapFolder)
	if not mapRoot then return end

	-- 4.5) Apply this map's sky (or restore the default)
	applySky(mapFolder)

	-- 5) Notify all connected clients
	MapChanged:FireAllClients(activeMapName, activeSettings)

	-- Expose map name so other server scripts can read it
	workspace:SetAttribute("ActiveMapName", mapName)

	print("[MapService] Loaded map: " .. mapName)
end

---------------------------------------------------------------------------
-- Handle late-joining players: send them the current map config
---------------------------------------------------------------------------
Players.PlayerAdded:Connect(function(player)
	if activeMapName and activeSettings then
		-- Small delay so the client's MapConfig module is ready
		task.defer(function()
			MapChanged:FireClient(player, activeMapName, activeSettings)
		end)
	end
end)

---------------------------------------------------------------------------
-- Load the initial map on game start
---------------------------------------------------------------------------
-- Pick the first (or only) map. When you add more maps, replace this
-- with voting / random / rotation logic.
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