--!strict

local PlaneConfig = {
	TAG = "CutscenePlane",

	COUNTDOWN_ATTR = "CountdownText",

	PLANE_STATE_ATTR = "PlaneState",

	TRIGGER_RANGE = 50,

	COUNTDOWN_SECONDS = 5,
}

function PlaneConfig._reload(data)
	if not data then return end
	if data.TRIGGER_RANGE then PlaneConfig.TRIGGER_RANGE = data.TRIGGER_RANGE end
	if data.COUNTDOWN_SECONDS then PlaneConfig.COUNTDOWN_SECONDS = data.COUNTDOWN_SECONDS end
end

return PlaneConfig
