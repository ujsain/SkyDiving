local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local JumpTracker = require(ServerScriptService.Analytics.JumpTrackerService)

local CutsceneRunner = {}
CutsceneRunner.__index = CutsceneRunner

local FLIGHT_DISTANCE = 400
local FLIGHT_TIME     = 6
local RESPAWN_DELAY   = 3
local FADE_TIME       = 0.5
local PLAYER_SPREAD   = 5

local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local threwRemote = EventHub.PlaneThrewPlayer

function CutsceneRunner.new(planeModel, spawnParts, originCFrame, remote)
	local self = setmetatable({}, CutsceneRunner)

	self._plane        = planeModel
	self._spawnParts   = spawnParts
	self._originCFrame = originCFrame
	self._remote       = remote
	self._busy         = false
	self._collisionSnapshot = nil

	return self
end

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

function CutsceneRunner:_hideRangeCircle()
	local circle = self._plane:FindFirstChild("RangeCircle")
	if circle and circle:IsA("BasePart") then
		self._circleTransparency = circle.Transparency
		circle.Transparency = 1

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

function CutsceneRunner:_showRangeCircle()
	local circle = self._plane:FindFirstChild("RangeCircle")
	if circle and circle:IsA("BasePart") and self._circleTransparency then
		circle.Transparency = self._circleTransparency
		self._circleTransparency = nil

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

function CutsceneRunner:run(playerList)
	if self._busy then return end
	self._busy = true

	local entries = getValidEntries(playerList)
	if #entries == 0 then
		self._busy = false
		return
	end

	local chosenSpawn = self._spawnParts[math.random(#self._spawnParts)]
	local skyCF     = chosenSpawn.CFrame
	local skyPos    = skyCF.Position
	local flightDir = skyCF.LookVector
	local rawRight  = skyCF.RightVector
	local rightDir  = Vector3.new(rawRight.X, 0, rawRight.Z).Unit

	for _, e in ipairs(entries) do
		self._remote:FireClient(e.player, "in")
	end
	task.wait(FADE_TIME)

	local half = (#entries - 1) / 2
	for i, e in ipairs(entries) do
		local offset = rightDir * ((i - 1) - half) * PLAYER_SPREAD
		local pos = skyPos + offset
		e.hrp.CFrame = CFrame.new(pos, pos + flightDir * 50)
	end

	local startPos = skyPos + flightDir * 40 + Vector3.new(0, -8, 0)
	local parkedRot = self._originCFrame.Rotation
	local startCF  = CFrame.new(startPos) * parkedRot
	self:_disableCollisions()
	self:_hideRangeCircle()
	self._plane:PivotTo(startCF)

	for _, e in ipairs(entries) do
		self._remote:FireClient(e.player, "out")
	end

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

	local endPos = startPos + flightDir * FLIGHT_DISTANCE
	local endCF  = CFrame.new(endPos) * parkedRot

	local elapsed = 0
	while elapsed < FLIGHT_TIME do
		elapsed += task.wait()
		local t = math.min(elapsed / FLIGHT_TIME, 1)
		self._plane:PivotTo(startCF:Lerp(endCF, t))
	end

	task.wait(RESPAWN_DELAY)
	self._plane:PivotTo(self._originCFrame)
	self:_restoreCollisions()
	self:_showRangeCircle()

	self._busy = false
end

return CutsceneRunner
