--!strict
-- BoundaryConfine
-- Thin event router. Owns the config and hands it to the Logic module on start.
-- Boundary is active only while the player is falling -- starts on playerStartedFalling,
-- stops on playerLanded (with a self-stop ground-detection safety net inside Logic).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic     = require(script:WaitForChild("Logic"))
local MapConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("MapConfig"))

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedFalling = EventHub.playerStartedFalling :: BindableEvent
local playerLanded = EventHub.playerLanded :: BindableEvent

playerStartedFalling.Event:Connect(function()
	-- Read boundary from current map config each dive
	local boundary = MapConfig.get("Boundary") or {}
	local CONFIG = {
		MIN_X = boundary.MIN_X or -315,
		MAX_X = boundary.MAX_X or 1000,
		MIN_Z = boundary.MIN_Z or -1000,
		MAX_Z = boundary.MAX_Z or 1000,
		PUSHBACK_SPEED = boundary.PUSHBACK_SPEED or 80,
		PUSHBACK_GAIN = boundary.PUSHBACK_GAIN or 8,
		DEADZONE = boundary.DEADZONE or 2,
		HARD_TELEPORT_BUFFER = boundary.HARD_TELEPORT_BUFFER or 150,
	}
	Logic.start(CONFIG)
end)

playerLanded.Event:Connect(Logic.stop)
