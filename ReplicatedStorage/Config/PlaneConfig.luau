--!strict
-- PlaneConfig
-- Single source of truth for plane-cutscene DEFAULTS. Required by both server
-- (PlaneSystem, CountdownTimer) and client (CountdownDisplay) so the trigger
-- range and countdown attribute name can never drift between them.
--
-- Per-plane overrides: add a Configuration child to the plane Model in Studio
-- with NumberValue children named "TriggerRange" and/or "CountdownSeconds".
-- If the Configuration or a value is missing, the default below is used.
--
-- Lives in ReplicatedStorage so both sides can require it. Frozen so consumers
-- can't accidentally mutate the table at runtime.

local PlaneConfig = {
	-- CollectionService tag identifying cutscene-capable plane Models.
	TAG = "CutscenePlane",

	-- Attribute name written by the server's CountdownTimer onto the plane Model.
	-- Clients read this each frame to drive the 2D countdown HUD.
	-- Value is a string: "5", "4", ..., "1", "GO!", or nil when not running.
	COUNTDOWN_ATTR = "CountdownText",

	-- Attribute name for the plane's current state.
	-- Values: "Idle", "Boarding", "InAir".
	PLANE_STATE_ATTR = "PlaneState",

	-- Studs from a plane's Core within which a player counts as "boarding".
	-- Server uses it to start the countdown and pick passengers; client uses it
	-- to decide whether to show the HUD for that plane.
	-- Override per plane: Configuration > TriggerRange (NumberValue).
	TRIGGER_RANGE = 50,

	-- How many seconds the boarding countdown lasts.
	-- Override per plane: Configuration > CountdownSeconds (NumberValue).
	COUNTDOWN_SECONDS = 5,
}

--- Called by MapConfig when a new map loads (optional overrides).
function PlaneConfig._reload(data)
	if not data then return end
	if data.TRIGGER_RANGE then PlaneConfig.TRIGGER_RANGE = data.TRIGGER_RANGE end
	if data.COUNTDOWN_SECONDS then PlaneConfig.COUNTDOWN_SECONDS = data.COUNTDOWN_SECONDS end
end

return PlaneConfig
