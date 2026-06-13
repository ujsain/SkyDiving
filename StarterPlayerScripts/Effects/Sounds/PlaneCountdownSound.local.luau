--[[
	PlaneCountdownSound (client)

	Plays a per-second tick during a plane's boarding countdown, plus a launch
	sound on "GO!" -- but ONLY for the plane the local player is actually
	standing at. Other planes counting down elsewhere on the map stay silent.

	How it hooks in:
	  The server's CountdownTimer publishes the count to each plane's
	  CountdownText attribute ("5".."1", "GO!", then nil). Attributes replicate,
	  so the client just listens for changes -- no RemoteEvent needed.

	When it ticks:
	  On each CountdownText change (5->4, 4->3, ...). There is deliberately NO
	  tick on entry -- the idle billboard already shows the start number, so the
	  timer re-setting it isn't a change; the first audible tick is the 5->4 step.

	"My plane" gating:
	  Proximity to the plane's Core decides which plane is yours, and the
	  plane's own PlaneState == "Boarding" confirms a countdown is live. Locked
	  bystanders in range are dropped (they carry NearLockedPlane == plane.Name;
	  eligible boarders don't). We intentionally do NOT gate on the player's
	  PlayerState: it only flips to "Boarding" from "Idle", so a player returning
	  from a flight stays "Landed"/"Gliding" and would never qualify.
]]

local Players           = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaneConfig  = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))
local SoundEffects = require(script.Parent.SoundEffects)

local player = Players.LocalPlayer

-- Sound asset ids (digits only). Fill these in.
local TickSound   = "128081469217417"    -- per-second countdown tick
local LaunchSound = "128081469217417"  -- plays on "GO!"

local TAG            = PlaneConfig.TAG
local COUNTDOWN_ATTR = PlaneConfig.COUNTDOWN_ATTR
local STATE_ATTR     = PlaneConfig.PLANE_STATE_ATTR

-- Keep the sounds resident so each tick fires with zero load delay.
task.spawn(function()
	SoundEffects.Preload({ TickSound, LaunchSound })
end)

local connected: { [Instance]: boolean } = {} -- avoids double-wiring a plane

-- Is the local character within this plane's boarding trigger range?
local function withinRange(plane: Instance): boolean
	local core = plane:FindFirstChild("Core", true)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not (core and core:IsA("BasePart") and hrp) then return false end

	-- Per-plane TriggerRange override (Configuration > TriggerRange), else default.
	local range = PlaneConfig.TRIGGER_RANGE
	local cfg = plane:FindFirstChild("Configuration")
	local tr = cfg and cfg:FindFirstChild("TriggerRange")
	if tr and tr:IsA("NumberValue") and tr.Value > 0 then
		range = tr.Value
	end

	return (hrp.Position - core.Position).Magnitude <= range
end

-- Play, but skip unfilled placeholder ids silently (real ids are digits only).
local function play(id: string, volume: number)
	if not id:match("^%d+$") then return end
	SoundEffects.Play(id, {volume = volume})
end

local function setupPlane(plane: Instance)
	if connected[plane] then return end
	connected[plane] = true

	-- Tick on each countdown change (5->4, 4->3, ...). No entry tick: re-setting
	-- the already-shown start number isn't a change, so the first audible tick
	-- is the 5->4 step.
	--
	-- Gate on the PLANE's state, not the player's. PlaneState == "Boarding" is
	-- set for the whole countdown, proximity picks THIS plane, and the
	-- NearLockedPlane check drops a locked bystander in range. (Player PlayerState
	-- only flips to "Boarding" from "Idle", so someone returning from a flight
	-- stays "Landed" and the ticks would silently never fire -- the old bug.)
	plane:GetAttributeChangedSignal(COUNTDOWN_ATTR):Connect(function()
		if plane:GetAttribute(STATE_ATTR) ~= "Boarding" then return end
		if player:GetAttribute("NearLockedPlane") == plane.Name then return end
		if not withinRange(plane) then return end

		local v = plane:GetAttribute(COUNTDOWN_ATTR)
		if tonumber(v) then
			play(TickSound, 0.6)
		elseif v == "GO!" then
			play(LaunchSound, 0.8)
		end
	end)
end

for _, plane in CollectionService:GetTagged(TAG) do
	setupPlane(plane)
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(setupPlane)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(plane)
	connected[plane] = nil
end)
