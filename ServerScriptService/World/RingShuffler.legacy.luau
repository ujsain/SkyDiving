--[[
	RingShuffler
	Manages ring Sets — only one Set is active at a time.
	Cycles sequentially (Set1 → Set2 → … → Set1) each time
	all players have landed.

	Disabling = parent-swap into ServerStorage.  If a Set isn't
	in Workspace it doesn't exist for the client: no rendering,
	no physics, no Touched events, no BillboardGuis. Nothing to
	track or restore.

	Expected map hierarchy:
	  Rings (Folder)
	    Set1 (Folder)  — contains Ring models tagged "Ring"
	    Set2 (Folder)
	    SetN …

	ServerStorage must contain a Folder named "__InactiveRingSets".
]]

local Players       = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local DEBOUNCE_CD = 2

local ACTIVE_STATES = {
	Boarding  = true,
	Cutscene  = true,
	Skydiving = true,
	Gliding   = true,
}

-- Pre-existing folder in ServerStorage (created manually, NOT by code)
local holdingFolder = ServerStorage:WaitForChild("__InactiveRingSets")

-- State
local orderedSets  = {}  -- { Set1, Set2, … } sorted by name
local currentIndex = 0
local ringsFolder  = nil -- Workspace.__ActiveMap … .Rings

---------------------------------------------------------------------------
-- Find the Rings folder in the active map
---------------------------------------------------------------------------
local function findRingsFolder()
	local activeMap = workspace:FindFirstChild("__ActiveMap")
	if not activeMap then return nil end
	return activeMap:FindFirstChild("Rings", true)
end

---------------------------------------------------------------------------
-- Collect every Set folder from the current Rings folder only.
-- Any stale sets left in the holding folder from a previous map
-- are destroyed first.
---------------------------------------------------------------------------
local function collectSets()
	-- Wipe leftovers from a previous map
	for _, child in ipairs(holdingFolder:GetChildren()) do
		child:Destroy()
	end

	orderedSets = {}
	currentIndex = 0
	ringsFolder = findRingsFolder()
	if not ringsFolder then return end

	for _, child in ipairs(ringsFolder:GetChildren()) do
		if child:IsA("Folder") then
			table.insert(orderedSets, child)
		end
	end

	table.sort(orderedSets, function(a, b) return a.Name < b.Name end)
end

---------------------------------------------------------------------------
-- Activate one set, stash all others in ServerStorage
---------------------------------------------------------------------------
local function activateSet(index)
	if #orderedSets == 0 then return end
	currentIndex = index

	for i, set in ipairs(orderedSets) do
		if i == index then
			set.Parent = ringsFolder       -- visible in Workspace
		else
			set.Parent = holdingFolder     -- invisible, server-only
		end
	end

	print("[RingShuffler] Activated ring set: " .. orderedSets[index].Name
		.. " (" .. currentIndex .. "/" .. #orderedSets .. ")")
end

---------------------------------------------------------------------------
-- Cycle to the next set sequentially
---------------------------------------------------------------------------
local function cycleNext()
	if #orderedSets == 0 then return end

	local nextIndex = (currentIndex % #orderedSets) + 1
	activateSet(nextIndex)
end

---------------------------------------------------------------------------
-- State helpers
---------------------------------------------------------------------------
local function anyoneActive(): boolean
	for _, player in ipairs(Players:GetPlayers()) do
		local state = player:GetAttribute("PlayerState")
		if state and ACTIVE_STATES[state] then
			return true
		end
	end
	return false
end

local lastSwitch = 0

local function onStateChanged()
	if anyoneActive() then return end

	local now = tick()
	if now - lastSwitch < DEBOUNCE_CD then return end
	lastSwitch = now

	cycleNext()
end

---------------------------------------------------------------------------
-- Hook player state changes
---------------------------------------------------------------------------
local function hookPlayer(player)
	player:GetAttributeChangedSignal("PlayerState"):Connect(onStateChanged)
end

for _, player in ipairs(Players:GetPlayers()) do
	hookPlayer(player)
end
Players.PlayerAdded:Connect(hookPlayer)

---------------------------------------------------------------------------
-- Map lifecycle: handles initial load AND map swaps.
-- Waits for a Rings folder to appear, activates Set1, then waits for
-- it to be destroyed (map unloaded) and loops back.
---------------------------------------------------------------------------
task.spawn(function()
	while true do
		-- Wait until a Rings folder exists
		while not findRingsFolder() do
			task.wait(1)
		end

		collectSets()
		if #orderedSets > 0 then
			activateSet(1)
		end

		-- Hold here until the Rings folder (or its map) is removed
		if ringsFolder then
			ringsFolder.AncestryChanged:Wait()
		end

		-- Map unloaded — reset state, loop will wait for the next map
		orderedSets = {}
		currentIndex = 0
		ringsFolder = nil
		task.wait(1) -- brief pause for new map to finish loading
	end
end)
