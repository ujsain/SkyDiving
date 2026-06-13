--[[
	MapConfig (ReplicatedStorage)
	Client-side hub for all map-specific settings.
	Receives config from the server via MapChanged RemoteEvent,
	stores the current map settings, and fires MapConfigChanged
	so other client modules can reload their values.

	Server writes:  MapChanged:FireAllClients(mapName, settingsTable)
	Client reads:   MapConfig.get(key)  or  MapConfig.getAll()
	Client listens: MapConfigChanged.Event:Connect(function(settings) ... end)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")

local MapConfig = {}

-- Defaults — used until the server sends the first MapChanged.
-- These match the current Map1 values so the game works identically
-- before any swap happens.
local DEFAULTS = {
	MapName = "Map1",

	-- Boundary rectangle (X/Z only, Y unconstrained)
	Boundary = {
		MIN_X = -315,
		MAX_X = 1000,
		MIN_Z = -1000,
		MAX_Z = 1000,
		PUSHBACK_SPEED = 80,
		HARD_TELEPORT_BUFFER = 150,
	},

	-- Fallback spawn CFrame if SpawnLocation isn't found
	FallbackSpawnCFrame = { -351, 13, 149.25, 0, 0, 0 },

	-- Wind
	Wind = {
		MinPushStrength  = 14,
		MaxPushStrength  = 25,
		SlowWindStrength = 2,
		DistanceThreshold = 500,
		FastWindParticles = 750,
		SlowWindParticles = 200,
	},

	-- Altitude
	Altitude = {
		HeightValues  = { 200, 800, 1500, 3000 },
		MinAltitude   = 0,
		StudsPerMeter = 1,
		CameraMassiveShakeHeight = 500,
	},

	-- Landing scoring tiers
	Scoring = {
		Tiers = {
			{ maxDist = 6,  score = 100, label = "Perfect!",   color = { 255, 215, 0 } },
			{ maxDist = 21, score = 70,  label = "Good!",      color = { 80, 255, 80 } },
			{ maxDist = 36, score = 50,  label = "Okay",       color = { 80, 180, 255 } },
		},
		Miss = { score = 0, label = "Try again!", color = { 255, 80, 80 } },
	},
}

-- The live config — starts as defaults, overwritten when server sends a map.
local _current = {}

-- Deep merge: fills in missing keys from defaults so partial map overrides work.
local function deepMerge(base, overrides)
	local result = {}
	for k, v in pairs(base) do
		if type(v) == "table" and type(overrides[k]) == "table" then
			result[k] = deepMerge(v, overrides[k])
		elseif overrides[k] ~= nil then
			result[k] = overrides[k]
		else
			result[k] = v
		end
	end
	-- Include keys in overrides that aren't in base
	for k, v in pairs(overrides) do
		if result[k] == nil then
			result[k] = v
		end
	end
	return result
end

-- Apply defaults on first require
_current = deepMerge(DEFAULTS, {})

--- Returns a section of the config by key (e.g. "Wind", "Boundary").
function MapConfig.get(key: string)
	return _current[key]
end

--- Returns the full settings table.
function MapConfig.getAll()
	return _current
end

--- Returns the name of the current map.
function MapConfig.getMapName(): string
	return _current.MapName or "Unknown"
end

--- Returns the current map root folder in workspace (or nil).
function MapConfig.getMapRoot(): Folder?
	return workspace:FindFirstChild("__ActiveMap")
end

--- Returns the fallback SpawnLocation CFrame.
function MapConfig.getFallbackSpawnCFrame(): CFrame
	local d = _current.FallbackSpawnCFrame
	if d then
		return CFrame.new(d[1], d[2], d[3])
	end
	return CFrame.new(0, 10, 0)
end

--- Finds the SpawnLocation inside the active map.
function MapConfig.getSpawnCFrame(): CFrame
	local mapRoot = MapConfig.getMapRoot()
	if mapRoot then
		for _, desc in ipairs(mapRoot:GetDescendants()) do
			if desc:IsA("SpawnLocation") then
				return desc.CFrame + Vector3.new(0, 3, 0)
			end
		end
	end
	return MapConfig.getFallbackSpawnCFrame()
end

--- Finds the Shop model inside the active map.
function MapConfig.getShop(): Model?
	local mapRoot = MapConfig.getMapRoot()
	if not mapRoot then return nil end
	return mapRoot:FindFirstChild("Shop")
end

--- Called when the server sends new map settings.
function MapConfig._apply(mapName: string, settings: { [string]: any })
	settings.MapName = mapName
	_current = deepMerge(DEFAULTS, settings)

	-- Push new values into each config module directly
	local WindConfig     = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("WindConfig"))
	local AltitudeConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("AltitudeConfig"))
	local PlaneConfig    = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))
	local LandingZone    = require(ReplicatedStorage:WaitForChild("LandingZone"))

	WindConfig._reload(_current.Wind)
	AltitudeConfig._reload(_current.Altitude)
	if PlaneConfig._reload then PlaneConfig._reload(_current.Plane) end
	LandingZone._invalidate()

	-- Fire MapConfigChanged for scripts that can't be required from here
	-- (e.g. AltitudeGui.Config lives in StarterGui)
	local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
	local evt = EventHub.MapConfigChanged
	if evt then evt:Fire(_current) end
end

-- Listen for server map changes (client only)
if RunService:IsClient() then
	local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
	local mapChangedRemote = EventHub.MapChanged

	mapChangedRemote.OnClientEvent:Connect(function(mapName, settings)
		MapConfig._apply(mapName, settings or {})
	end)
end

return MapConfig
