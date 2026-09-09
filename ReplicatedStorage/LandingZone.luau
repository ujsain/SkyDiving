local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local LandingZone = {}

local _zone: BasePart? = nil
local _podium: Folder? = nil
local _cachedPosition: Vector3? = nil

function LandingZone._invalidate()
	_zone = nil
	_podium = nil
	_cachedPosition = nil
end

function LandingZone.getPodium(): Folder?
	if _podium and _podium.Parent then return _podium end
	local mapRoot = workspace:FindFirstChild("__ActiveMap")
	if not mapRoot then return nil end
	_podium = mapRoot:FindFirstChild("Podium")
	return _podium
end

function LandingZone.getPart(): BasePart?
	if _zone and _zone.Parent then return _zone end
	local podium = LandingZone.getPodium()
	if not podium then return nil end
	_zone = podium:FindFirstChild("Tier10")
	if _zone and not _zone:IsA("BasePart") then _zone = nil end
	if _zone then
		_cachedPosition = _zone.Position
	end
	return _zone
end

function LandingZone.getPosition(): Vector3?
	local zone = LandingZone.getPart()
	if zone then return zone.Position end
	return _cachedPosition
end

function LandingZone.get(): number?
	local char = LocalPlayer.Character
	if not char then return nil end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local zonePos = LandingZone.getPosition()
	if not zonePos then return nil end

	local dx = root.Position.X - zonePos.X
	local dz = root.Position.Z - zonePos.Z
	return math.sqrt(dx * dx + dz * dz)
end

return LandingZone
