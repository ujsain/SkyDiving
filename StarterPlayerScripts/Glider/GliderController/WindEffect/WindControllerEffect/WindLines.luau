--[=[

WindShake- High performance wind effect for leaves and foliage
by: boatbomber, CloneTrooper1019

Docs: https://devforum.roblox.com/t/wind-shake-high-performance-wind-effect-for-leaves-and-foliage/1039806/1

--]=]

local RunService = game:GetService("RunService")
local Terrain = workspace:FindFirstChildOfClass("Terrain")

local EMPTY_TABLE = {}
local OFFSET = Vector3.new(0,0.1,0)

local module = {}

module.UpdateQueue      = table.create(10)
-- Spawn-rate state (lives on the module so it can be tweaked live without
-- re-initing, which would destroy in-flight trails).
module.SpawnRate        = 1/25     -- spawn interval in seconds; Init overwrites
module.SpawningEnabled  = false    -- Init sets true; StopSpawning sets false

function module:Init(Settings)
	-- Set defaults
	module.Lifetime = Settings.Lifetime or 3
	module.Direction = Settings.Direction or Vector3.new(1,0,0)
	module.Speed = Settings.Speed or 6
	
	-- Clear any old stuff
	if module.UpdateConnection then
		module.UpdateConnection:Disconnect()
		module.UpdateConnection = nil
	end
	
	for _, WindLine in ipairs(module.UpdateQueue) do
		WindLine.Attachment0:Destroy()
		WindLine.Attachment1:Destroy()
		WindLine.Trail:Destroy()
	end
	table.clear(module.UpdateQueue)
	
	module.LastSpawned = os.clock()
	-- Spawn rate is stored on the module (not a closure local) so it can be
	-- updated live via SetSpawnRate without re-initing. Re-initing would clear
	-- the queue and reset the visual density to zero, which defeats the purpose
	-- of the prewarm cycle.
	module.SpawnRate = 1/(Settings.SpawnRate or 25)
	module.SpawningEnabled = true
	
	-- Setup logic loop
	module.UpdateConnection = RunService.Heartbeat:Connect(function()
		local Clock = os.clock()
		
		-- Spawn handler: only spawns while SpawningEnabled is true. When
		-- StopSpawning() is called, this block is skipped and the existing
		-- trails are left to die naturally over their remaining Lifetime,
		-- producing a gradual visual fade-out instead of a sudden disappearance.
		-- Catches up multiple lines per frame (the original code used a single
		-- `if`, which capped effective spawn rate at the framerate ~60/sec at
		-- 60 FPS regardless of the configured SpawnRate). SPAWN_CAP_PER_FRAME
		-- is a safety ceiling so a long frame hitch doesn't cause an avalanche.
		if module.SpawningEnabled then
			local SPAWN_CAP_PER_FRAME = 10
			local spawnedThisFrame = 0
			while Clock - module.LastSpawned > module.SpawnRate and spawnedThisFrame < SPAWN_CAP_PER_FRAME do
				module:Create()
				-- Advance LastSpawned by exactly one interval (not Clock), so any
				-- residual time carries into the next iteration / next frame. This
				-- is what lets effective rate match SpawnRate instead of being
				-- truncated to one-per-frame.
				module.LastSpawned = module.LastSpawned + module.SpawnRate
				spawnedThisFrame = spawnedThisFrame + 1
			end
			-- If we hit the per-frame cap with debt still owed (huge SpawnRate or
			-- a long frame), drop the leftover backlog so we don't snowball into
			-- the next frame and stutter.
			if Clock - module.LastSpawned > module.SpawnRate then
				module.LastSpawned = Clock
			end
		end
		
		-- Update queue handler
		debug.profilebegin("Wind Lines")
		for i, WindLine in ipairs(module.UpdateQueue) do
			
			local AliveTime = Clock-WindLine.StartClock
			if AliveTime >= WindLine.Lifetime then
				-- Destroy the objects
				WindLine.Attachment0:Destroy()
				WindLine.Attachment1:Destroy()
				WindLine.Trail:Destroy()
				
				-- unordered remove at this index
				local Length = #module.UpdateQueue
				module.UpdateQueue[i] = module.UpdateQueue[Length]
				module.UpdateQueue[Length] = nil
				
				continue
			end
			
			WindLine.Trail.MaxLength = 20 - (20*(AliveTime/WindLine.Lifetime))
			
			local SeededClock = (Clock+WindLine.Seed)*(WindLine.Speed*0.2)
			local StartPos = WindLine.Position
			WindLine.Attachment0.WorldPosition = (
				CFrame.new(StartPos, StartPos+WindLine.Direction) * CFrame.new(0,0,WindLine.Speed * -AliveTime)
			).Position + Vector3.new(math.sin(SeededClock)*0.5,math.sin(SeededClock)*0.8,math.sin(SeededClock)*0.5)
			
			WindLine.Attachment1.WorldPosition = WindLine.Attachment0.WorldPosition + OFFSET
			
		end
		debug.profileend()

		-- Auto-finalize: if StopSpawning() was called and the queue has
		-- drained naturally (the last live trail's Lifetime expired), tear
		-- down the Heartbeat connection. From here, the next Init() rebuilds
		-- everything from scratch.
		if not module.SpawningEnabled and #module.UpdateQueue == 0 then
			if module.UpdateConnection then
				module.UpdateConnection:Disconnect()
				module.UpdateConnection = nil
			end
		end
	end)


end

function module:Cleanup()
	
	if module.UpdateConnection then
		module.UpdateConnection:Disconnect()
		module.UpdateConnection = nil
	end

	for _, WindLine in ipairs(module.UpdateQueue) do
		WindLine.Attachment0:Destroy()
		WindLine.Attachment1:Destroy()
		WindLine.Trail:Destroy()
	end
	table.clear(module.UpdateQueue)
	module.SpawningEnabled = false
end

-- Stop spawning new lines but keep the update loop running so the existing
-- trails play out over their remaining Lifetime, giving a gradual visual
-- fade-out. The loop self-disconnects in the auto-finalize block once the
-- queue empties. Use this instead of Cleanup() when you want a soft stop.
function module:StopSpawning()
	module.SpawningEnabled = false
end

-- Live-update the spawn rate without re-initing (which would clear the queue
-- and reset visual density to zero). Use this to ramp from PREWARM_SPAWN_RATE
-- to the full burst rate without disturbing warmed-up trails.
function module:SetSpawnRate(rate)
	if not rate or rate <= 0 then
		warn("[WindLines] SetSpawnRate expects rate > 0; got: " .. tostring(rate))
		return
	end
	module.SpawnRate = 1/rate
end

function module:Create(Settings)
	debug.profilebegin("Add Wind Line")
	
	Settings = Settings or EMPTY_TABLE

	local Lifetime = Settings.Lifetime or module.Lifetime
	local Position = Settings.Position or (workspace.CurrentCamera.CFrame*CFrame.Angles(math.rad(math.random(-30,70)),math.rad(math.random(-160,160)),0))*CFrame.new(0,0,math.random(100,1000)*-0.1).Position
	local Direction = Settings.Direction or module.Direction
	local Speed = Settings.Speed or module.Speed
	if Speed <= 0 then return end

	local Attachment0 = Instance.new("Attachment")
	local Attachment1 = Instance.new("Attachment")
	
	local Trail = Instance.new("Trail")
	Trail.Attachment0 = Attachment0
	Trail.Attachment1 = Attachment1
	Trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0,0.3),
		NumberSequenceKeypoint.new(0.2,1),
		NumberSequenceKeypoint.new(0.8,1),
		NumberSequenceKeypoint.new(1,0.3),
	})
	Trail.Transparency = NumberSequence.new(0.7)
	Trail.FaceCamera = true
	Trail.Parent = Attachment0

	Attachment0.WorldPosition = Position
	Attachment1.WorldPosition = Position+OFFSET
	
	local WindLine = {
		Attachment0 = Attachment0;
		Attachment1 = Attachment1;
		Trail = Trail;
		Lifetime = Lifetime+(math.random(-10,10)*0.1);
		Position = Position;
		Direction = Direction;
		Speed = Speed+(math.random(-10,10)*0.1);
		StartClock = os.clock();
		Seed = math.random(1,1000)*0.1;
	}
	
	module.UpdateQueue[#module.UpdateQueue+1] = WindLine

	Attachment0.Parent = Terrain
	Attachment1.Parent = Terrain
	
	debug.profileend()
end

return module
