--[[
    AltitudeConfig (shared)
    Single source of truth for altitude tiers, used by:
      - StarterGui.AltitudeGui          (UI bar + threshold markers)
      - ServerScriptService.PlaneSystem (jump spawn altitude)

    Change HeightValues here and both the GUI and the plane
    spawn altitude update automatically.
]]

local AltitudeConfig = {}

-- Altitude tiers in METERS, bottom -> top (must be 4 entries)
AltitudeConfig.HeightValues = {200, 800, 1500, 3000}

AltitudeConfig.MinAltitude   = 0
AltitudeConfig.StudsPerMeter = 1
AltitudeConfig.ShowGliderHeight = AltitudeConfig.HeightValues[1]
AltitudeConfig.GliderGUIShowHeight = AltitudeConfig.HeightValues[2]

AltitudeConfig.CameraMassiveShakeHeight = 500


function AltitudeConfig:GetMaxAltitude()
	return self.HeightValues[#self.HeightValues]
end

-- Max altitude expressed in studs (what world Y should be)
function AltitudeConfig:GetMaxAltitudeStuds()
	return self:GetMaxAltitude() * self.StudsPerMeter
end

--- Called by MapConfig when a new map loads.
function AltitudeConfig._reload(data)
	if not data then return end
	if data.HeightValues then
		AltitudeConfig.HeightValues = data.HeightValues
		AltitudeConfig.ShowGliderHeight = data.HeightValues[1]
		AltitudeConfig.GliderGUIShowHeight = data.HeightValues[2]
	end
	if data.MinAltitude ~= nil then AltitudeConfig.MinAltitude = data.MinAltitude end
	if data.StudsPerMeter ~= nil then AltitudeConfig.StudsPerMeter = data.StudsPerMeter end
	if data.CameraMassiveShakeHeight ~= nil then
		AltitudeConfig.CameraMassiveShakeHeight = data.CameraMassiveShakeHeight
	end
end

return AltitudeConfig