local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")

local MapConfig = {}

local DEFAULTS = {
	MapName = "Map1",

	Boundary = {
		MIN_X = -315,
		MAX_X = 1000,
		MIN_Z = -1000,
		MAX_Z = 1000,
		PUSHBACK_SPEED = 80,
		HARD_TELEPORT_BUFFER = 150,
	},

	FallbackSpawnCFrame = { -351, 13, 149.25, 0, 0, 0 },

	Wind = {
		MinPushStrength  = 14,
		MaxPushStrength  = 25,
		SlowWindStrength = 2,
		DistanceThreshold = 500,
		FastWindParticles = 750,
		SlowWindParticles = 200,
	},

	Altitude = {
		HeightValues  = { 200, 800, 1500, 3000 },
		MinAltitude   = 0,
		StudsPerMeter = 1,
		CameraMassiveShakeHeight = 500,
	},

	Scoring = {
		Tiers = {
			{ maxDist = 6,  score = 100, label = "Perfect!",   color = { 255, 215, 0 } },
			{ maxDist = 21, score = 70,  label = "Good!",      color = { 80, 255, 80 } },
			{ maxDist = 36, score = 50,  label = "Okay",       color = { 80, 180, 255 } },
		},
		Miss = { score = 0, label = "Try again!", color = { 255, 80, 80 } },
	},
}

local _current = {}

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
	for k, v in pairs(overrides) do
		if result[k] == nil then
			result[k] = v
		end
	end
	return result
end

_current = deepMerge(DEFAULTS, {})

function MapConfig.get(key: string)
	return _current[key]
end

function MapConfig.getAll()
	return _current
end

function MapConfig.getMapName(): string
	return _current.MapName or "Unknown"
end

function MapConfig.getMapRoot(): Folder?
	return workspace:FindFirstChild("__ActiveMap")
end

function MapConfig.getFallbackSpawnCFrame(): CFrame
	local d = _current.FallbackSpawnCFrame
	if d then
		return CFrame.new(d[1], d[2], d[3])
	end
	return CFrame.new(0, 10, 0)
end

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

function MapConfig.getShop(): Model?
	local mapRoot = MapConfig.getMapRoot()
	if not mapRoot then return nil end
	return mapRoot:FindFirstChild("Shop")
end

function MapConfig._apply(mapName: string, settings: { [string]: any })
	settings.MapName = mapName
	_current = deepMerge(DEFAULTS, settings)

	local WindConfig     = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("WindConfig"))
	local AltitudeConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("AltitudeConfig"))
	local PlaneConfig    = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))
	local LandingZone    = require(ReplicatedStorage:WaitForChild("LandingZone"))

	WindConfig._reload(_current.Wind)
	AltitudeConfig._reload(_current.Altitude)
	if PlaneConfig._reload then PlaneConfig._reload(_current.Plane) end
	LandingZone._invalidate()

	local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
	local evt = EventHub.MapConfigChanged
	if evt then evt:Fire(_current) end
end

if RunService:IsClient() then
	local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
	local mapChangedRemote = EventHub.MapChanged

	mapChangedRemote.OnClientEvent:Connect(function(mapName, settings)
		MapConfig._apply(mapName, settings or {})
	end)
end

return MapConfig
