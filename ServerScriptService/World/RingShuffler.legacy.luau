local Players       = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local DEBOUNCE_CD = 2

local ACTIVE_STATES = {
	Boarding  = true,
	Cutscene  = true,
	Skydiving = true,
	Gliding   = true,
}

local holdingFolder = ServerStorage:WaitForChild("__InactiveRingSets")

local orderedSets  = {}
local currentIndex = 0
local ringsFolder  = nil

local function findRingsFolder()
	local activeMap = workspace:FindFirstChild("__ActiveMap")
	if not activeMap then return nil end
	return activeMap:FindFirstChild("Rings", true)
end

local function collectSets()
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

local function activateSet(index)
	if #orderedSets == 0 then return end
	currentIndex = index

	for i, set in ipairs(orderedSets) do
		if i == index then
			set.Parent = ringsFolder
		else
			set.Parent = holdingFolder
		end
	end

	print("[RingShuffler] Activated ring set: " .. orderedSets[index].Name
		.. " (" .. currentIndex .. "/" .. #orderedSets .. ")")
end

local function cycleNext()
	if #orderedSets == 0 then return end

	local nextIndex = (currentIndex % #orderedSets) + 1
	activateSet(nextIndex)
end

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

local function hookPlayer(player)
	player:GetAttributeChangedSignal("PlayerState"):Connect(onStateChanged)
end

for _, player in ipairs(Players:GetPlayers()) do
	hookPlayer(player)
end
Players.PlayerAdded:Connect(hookPlayer)

task.spawn(function()
	while true do
		while not findRingsFolder() do
			task.wait(1)
		end

		collectSets()
		if #orderedSets > 0 then
			activateSet(1)
		end

		if ringsFolder then
			ringsFolder.AncestryChanged:Wait()
		end

		orderedSets = {}
		currentIndex = 0
		ringsFolder = nil
		task.wait(1)
	end
end)
