-- WindConfig
-- Simple continuous wind that blows from one direction while gliding.
-- Direction is picked once when the glider opens; wind pushes the player
-- gently the entire time until they land.
--
-- Values are reloaded per-map by MapConfig._apply().

local WindConfig = {
	-- Normal push force range (studs/sec) when player is within DistanceThreshold.
	-- A random value between Min and Max is picked once when the glider opens.
	MinPushStrength = 14,
	MaxPushStrength = 25,

	-- Weaker push force (studs/sec) when player is far from LandingZone.
	SlowWindStrength = 2,

	-- Horizontal distance threshold (studs) from LandingZone.
	-- Beyond this distance  -> SlowWindStrength + SlowWindParticles
	-- Inside this distance  -> PushStrength + FastWindParticles
	DistanceThreshold = 500,

	-- Wind line particle spawn rates (particles/sec).
	FastWindParticles = 750,
	SlowWindParticles = 200,
}

--- Called by MapConfig when a new map loads. Overwrites fields in place.
function WindConfig._reload(data)
	if not data then return end
	for k, v in pairs(data) do
		if WindConfig[k] ~= nil and k ~= "_reload" then
			WindConfig[k] = v
		end
	end
end

return WindConfig
