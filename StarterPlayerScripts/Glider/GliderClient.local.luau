-- GliderClient
-- ONE script drives every glider tool the player picks up.
-- Finds gliders by CollectionService tag "Glider", reads their attributes
-- as config, and hands them to the shared GliderController.
--
-- Also manages the per-tool glide ANIMATION from here (not from a
-- LocalScript inside the tool) because this script outlives every tool
-- clone. A LocalScript parented inside the tool gets torn down alongside
-- it, so its Unequipped / Destroying handlers race against deferred
-- signals and often lose, leaving the AnimationTrack stranded on the
-- character's Animator.

local CollectionService = game:GetService("CollectionService")
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GliderController   = require(script.Parent:WaitForChild("GliderController"))
local SkydiveController  = require(script.Parent.Parent:WaitForChild("SkyDive"):WaitForChild("SkydiveController"))

local player         = Players.LocalPlayer
local GLIDER_TAG     = "Glider"
local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")

-- All events via the central EventHub module
local EventHub = require(ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedGliding = EventHub.playerStartedGliding
local playerLanded = EventHub.playerLanded
local stateRemote = EventHub.PlayerStateChanged

-- Server-only unequip: ToolEquip clones/destroys live Tool instances
-- which must happen on the server to replicate to other players.
local requestToolEquip = EventHub.RequestToolEquip

-- Read per-tool attributes as a config table.
-- Any nil values here fall through to GliderController's defaults.
local function readConfig(tool)
	return {
		MaxFallSpeed    = tool:GetAttribute("MaxFallSpeed"),
		HorizontalSpeed = tool:GetAttribute("HorizontalSpeed"),
		HorizontalAccel = tool:GetAttribute("HorizontalAccel"),
		TiltAngle       = tool:GetAttribute("TiltAngle"),
		TiltAccel       = tool:GetAttribute("TiltAccel"),
		OpenPopVelocity = tool:GetAttribute("OpenPopVelocity"),
		WindResistance  = tool:GetAttribute("WindResistance"),
	}
end

local function isAirborne(humanoid)
	return humanoid:GetState() == Enum.HumanoidStateType.Freefall
		or humanoid.FloorMaterial == Enum.Material.Air
end

-- Raycast downward ignoring player characters and rings to confirm real
-- solid ground. Prevents mid-air collisions from false-triggering a landing.
local RAY_DISTANCE = 6
local function isRealGround(character)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return false end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludeList = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(excludeList, p.Character)
		end
	end
	for _, ring in ipairs(CollectionService:GetTagged("Ring")) do
		table.insert(excludeList, ring)
	end
	params.FilterDescendantsInstances = excludeList

	local result = workspace:Raycast(root.Position, Vector3.new(0, -RAY_DISTANCE, 0), params)
	if not result then return false end
	return result.Instance.CanCollide or result.Instance:FindFirstAncestor("TeleportPoint") ~= nil
end

---------------------------------------------------------------------------
-- Animation helpers
-- Reads "GlideAnimId" attribute from the tool and loads a track on the
-- character's Animator. Returns the track, or nil if no attribute.
---------------------------------------------------------------------------
local function loadGlideAnim(tool, character)
	local animId = tool:GetAttribute("GlideAnimId")
	if not animId or animId == "" then return nil end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return nil end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local anim = Instance.new("Animation")
	anim.AnimationId = animId
	local track = animator:LoadAnimation(anim)
	anim:Destroy() -- Animation instance was only needed to load; asset stays cached

	track.Priority = Enum.AnimationPriority.Action4
	track.Looped   = true
	return track
end

local function stopAndDestroyTrack(track)
	if not track then return end
	track.Looped = false
	track:Stop()
	track:Destroy()
end

---------------------------------------------------------------------------
-- Per-tool binding
---------------------------------------------------------------------------
local bound = {}  -- tool -> true, so we never double-bind the same clone

-- Resolve whether a tagged glider belongs to ANOTHER player. An equipped glider
-- sits under its owner's character, which replicates to every client -- so our
-- world contains other players' gliders too, and we must not manage those. We
-- default to "not theirs" when the tool isn't under any character (e.g. our own
-- Backpack, which other clients can't even see), so we never accidentally skip
-- our own glider.
local function belongsToAnotherPlayer(tool)
	local model = tool:FindFirstAncestorWhichIsA("Model")
	while model do
		local owner = Players:GetPlayerFromCharacter(model)
		if owner then
			return owner ~= player
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return false
end

local function bindTool(tool)
	if bound[tool] then return end
	-- Skip templates that live in ReplicatedStorage.Gliders; only bind live clones
	if tool:IsDescendantOf(GLIDERS_FOLDER) then return end
	if not tool:IsA("Tool") then return end
	-- Only manage the LOCAL player's gliders. Another player's equipped glider is
	-- also tagged "Glider" and replicates into our world; binding it would let
	-- THEIR landing (which destroys their glider) run our cleanup and stop OUR
	-- glide. The cleanup guard below is the second line of defense.
	if belongsToAnotherPlayer(tool) then return end
	bound[tool] = true

	local stateConn
	local equipped       = false
	local unequipPending  = false   -- guards against multiple StateChanged fires
	local glideTrack      = nil     -- AnimationTrack, managed here
	local isOurs         = false    -- set true once Equipped fires (owner-only event)

	-- Shared cleanup: called by both Unequipped and AncestryChanged.
	-- Idempotent -- safe to call more than once.
	local function cleanup()
		-- Only tear down the shared controller for OUR glider. Tool.Equipped fires
		-- only on the owning client, so isOurs is true exclusively for the local
		-- player's glider. Without this, a remote player's glider being destroyed
		-- when THEY land (replicated to us as AncestryChanged parent=nil) would
		-- call GliderController.stop() and Resume our skydive -- killing our glide,
		-- the "everyone drops at full gravity when one player lands" bug.
		if not isOurs then return end
		equipped      = false
		unequipPending = false

		if stateConn then
			stateConn:Disconnect()
			stateConn = nil
		end

		GliderController.stop()

		-- Stop glide animation (the whole reason this lives here)
		stopAndDestroyTrack(glideTrack)
		glideTrack = nil

		-- Give skydive control back
		local skydive = SkydiveController.getActive()
		if skydive then skydive:Resume() end
	end

	tool.Equipped:Connect(function()
		isOurs        = true   -- Equipped only fires on the owning client
		equipped      = true
		unequipPending = false
		local character = player.Character
		if not character then return end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then return end

		local config = readConfig(tool)

		-- Load and play the glide animation (if the tool defines one)
		stopAndDestroyTrack(glideTrack) -- defensive: clear any prior track
		glideTrack = loadGlideAnim(tool, character)
		if glideTrack then
			glideTrack:Play()
		end

		-- Hand off from skydive -> glide
		local skydive = SkydiveController.getActive()
		if skydive then skydive:Suspend() end

		if isAirborne(humanoid) then
			GliderController.start(character, config)
			playerStartedGliding:Fire()
			stateRemote:FireServer("Gliding")
		end

		stateConn = humanoid.StateChanged:Connect(function(_, newState)
			if not equipped then return end
			if newState == Enum.HumanoidStateType.Freefall then
				GliderController.start(character, config)
			else
				-- Confirm real ground beneath us (not another player)
				if not isRealGround(character) then return end

				-- Guard: only fire unequip once per equip cycle. StateChanged
				-- can fire several non-Freefall states in quick succession
				-- (Landing -> Landed -> Running) before the first round-trip
				-- completes, which would cause repeated server warns.
				if unequipPending then return end
				unequipPending = true

				playerLanded:Fire()
				stateRemote:FireServer("Landed")
				requestToolEquip:FireServer("unequip", tool.Name)
			end
		end)
	end)

	tool.Unequipped:Connect(cleanup)

	-- Belt and suspenders: if the tool is destroyed while equipped,
	-- Unequipped may not fire due to deferred signals. AncestryChanged
	-- with parent == nil is the last-resort fallback.
	tool.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			cleanup()
			bound[tool] = nil
		end
	end)
end

-- Bind anything already present + anything added later (e.g. cloned by ToolEquip)
for _, tool in ipairs(CollectionService:GetTagged(GLIDER_TAG)) do
	bindTool(tool)
end
CollectionService:GetInstanceAddedSignal(GLIDER_TAG):Connect(bindTool)