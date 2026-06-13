--[[
	CutsceneRunner (class-based)
	Each plane gets its own runner instance via CutsceneRunner.new()
	so multiple planes can run cutscenes independently.

	Usage:
		local CutsceneRunner = require(...)
		local runner = CutsceneRunner.new(planeModel, spawnPart, originCFrame, remote)
		runner:isBusy()
		runner:run(playerList)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local JumpTracker = require(ServerScriptService.Analytics.JumpTrackerService)

local CutsceneRunner = {}
CutsceneRunner.__index = CutsceneRunner

-- Config
local FLIGHT_DISTANCE = 400
local FLIGHT_TIME     = 6
local RESPAWN_DELAY   = 3
local FADE_TIME       = 0.5
local PLAYER_SPREAD   = 5  -- studs between teleported players

-- Skydive trigger remote (shared across all planes)
local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local threwRemote = EventHub.PlaneThrewPlayer

--- Creates a new runner bound to a specific plane.
-- spawnParts: array of BaseParts named "SpawnPosition". One is chosen at
-- random each time :run() is called.  If only one exists, that one is always used.
function CutsceneRunner.new(planeModel, spawnParts, originCFrame, remote)
	local self = setmetatable({}, CutsceneRunner)

	self._plane        = planeModel
	self._spawnParts   = spawnParts   -- list of SpawnPosition parts
	self._originCFrame = originCFrame
	self._remote       = remote
	self._busy         = false
	self._collisionSnapshot = nil  -- populated only while plane is airborne

	return self
end

--- Snapshots every BasePart's CanCollide state, then sets them all to false.
-- Called right before the plane teleports up so falling players can't land on it.
function CutsceneRunner:_disableCollisions()
	local snapshot = {}
	for _, d in ipairs(self._plane:GetDescendants()) do
		if d:IsA("BasePart") then
			snapshot[d] = d.CanCollide
			d.CanCollide = false
		end
	end
	self._collisionSnapshot = snapshot
end

--- Restores each BasePart's original CanCollide value.
-- Parts that were intentionally non-collidable stay that way.
function CutsceneRunner:_restoreCollisions()
	local snapshot = self._collisionSnapshot
	if not snapshot then return end
	for part, wasCollidable in pairs(snapshot) do
		if part.Parent then
			part.CanCollide = wasCollidable
		end
	end
	self._collisionSnapshot = nil
end

--- Hides the RangeCircle while the plane is airborne.
function CutsceneRunner:_hideRangeCircle()
	local circle = self._plane:FindFirstChild("RangeCircle")
	if circle and circle:IsA("BasePart") then
		self._circleTransparency = circle.Transparency
		circle.Transparency = 1

		-- Also hide the torus Mesh and disable its effects
		local mesh = circle:FindFirstChild("Mesh")
		if mesh and mesh:IsA("MeshPart") then
			self._meshTransparency = mesh.Transparency
			mesh.Transparency = 1
			for _, child in ipairs(mesh:GetChildren()) do
				if child:IsA("ParticleEmitter") or child:IsA("PointLight") then
					child.Enabled = false
				end
			end
		end
	end
end

--- Restores the RangeCircle once the plane is parked again.
function CutsceneRunner:_showRangeCircle()
	local circle = self._plane:FindFirstChild("RangeCircle")
	if circle and circle:IsA("BasePart") and self._circleTransparency then
		circle.Transparency = self._circleTransparency
		self._circleTransparency = nil

		-- Restore the torus Mesh (effects stay off until player re-enters range)
		local mesh = circle:FindFirstChild("Mesh")
		if mesh and mesh:IsA("MeshPart") and self._meshTransparency then
			mesh.Transparency = self._meshTransparency
			self._meshTransparency = nil
		end
	end
end

function CutsceneRunner:isBusy()
	return self._busy
end

--- Filters the list to players who still have a valid character.
local function getValidEntries(playerList)
	local entries = {}
	for _, player in ipairs(playerList) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			table.insert(entries, { player = player, hrp = hrp })
		end
	end
	return entries
end

--- Runs the full cutscene for every player in playerList.
function CutsceneRunner:run(playerList)
	if self._busy then return end
	self._busy = true

	local entries = getValidEntries(playerList)
	if #entries == 0 then
		self._busy = false
		return
	end

	-- Pick a random SpawnPosition (or the only one if there's just one)
	local chosenSpawn = self._spawnParts[math.random(#self._spawnParts)]
	local skyCF     = chosenSpawn.CFrame
	local skyPos    = skyCF.Position
	local flightDir = skyCF.LookVector
	local rawRight  = skyCF.RightVector
	local rightDir  = Vector3.new(rawRight.X, 0, rawRight.Z).Unit

	-- 1) Fade ALL players to black
	for _, e in ipairs(entries) do
		self._remote:FireClient(e.player, "in")
	end
	task.wait(FADE_TIME)

	-- 2) Teleport each player, spread along the right axis
	local half = (#entries - 1) / 2
	for i, e in ipairs(entries) do
		local offset = rightDir * ((i - 1) - half) * PLAYER_SPREAD
		local pos = skyPos + offset
		e.hrp.CFrame = CFrame.new(pos, pos + flightDir * 50)
	end

	-- 3) Position plane 40 studs ahead, 8 studs below eye line.
	-- Disable collisions for the airborne portion so skydivers can't land on the
	-- plane and accidentally trigger playerLanded. Original states are restored
	-- once the plane returns to its parked position in step 6.
	local startPos = skyPos + flightDir * 40 + Vector3.new(0, -8, 0)
	-- Keep the plane's PARKED rotation for the whole flight; only the position
	-- moves. This guarantees the in-air orientation matches the parked one, so
	-- the plane never snaps/twists on takeoff or landing.
	local parkedRot = self._originCFrame.Rotation
	local startCF  = CFrame.new(startPos) * parkedRot
	self:_disableCollisions()
	self:_hideRangeCircle()
	self._plane:PivotTo(startCF)

	-- 4) Fade ALL back in
	for _, e in ipairs(entries) do
		self._remote:FireClient(e.player, "out")
	end

	-- 4b) Mark players as in-cutscene, then tell each client to start the skydive fall
	local participantIds = {}
	for _, e in ipairs(entries) do
		table.insert(participantIds, e.player.UserId)
	end
	for _, e in ipairs(entries) do
		e.player:SetAttribute("PlayerState", "Cutscene")
	end
	local spawnHeight = skyPos.Y
	for _, e in ipairs(entries) do
		threwRemote:FireClient(e.player, participantIds, spawnHeight)
		JumpTracker.OpenJump(e.player, self._plane.Name)
	end

	-- 5) Fly the plane forward
	local endPos = startPos + flightDir * FLIGHT_DISTANCE
	local endCF  = CFrame.new(endPos) * parkedRot

	local elapsed = 0
	while elapsed < FLIGHT_TIME do
		elapsed += task.wait()
		local t = math.min(elapsed / FLIGHT_TIME, 1)
		self._plane:PivotTo(startCF:Lerp(endCF, t))
	end

	-- 6) Pause, then snap plane back to parked position and restore collisions.
	task.wait(RESPAWN_DELAY)
	self._plane:PivotTo(self._originCFrame)
	self:_restoreCollisions()
	self:_showRangeCircle()

	self._busy = false
end

return CutsceneRunner