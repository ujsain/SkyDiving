-- SkipController
-- Shows a Skip button after the player has been falling/gliding for SKIP_DELAY
-- seconds. When clicked, fades to black, tears down the fall + glider, teleports
-- the player back to the airport SpawnLocation, and fades back to clear.
--
-- Wiring:
--   playerStartedFalling -> arm the timer
--   playerLanded         -> cancel timer + hide button (works for natural land)
--   character respawn    -> cancel timer + hide button (death / void / reset)
--
-- On click we fire playerLanded("SkipButtonClicked") so the cleanup chain
-- (UI hide, boundary, input difficulty, diving effects) runs normally, while
-- listeners that should NOT run on skip (RespawnAfterLanding, LandingScoreClient)
-- check the reason argument and bail out.
--[[
local CollectionService = game:GetService("CollectionService")
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local SkydiveController = require(script.Parent:WaitForChild("SkydiveController"))
local MapConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("MapConfig"))
local ScreenFade = require(
	player:WaitForChild("PlayerScripts")
		:WaitForChild("CutScene")
		:WaitForChild("ScreenFade")
)

local EventHub             = require(ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedFalling = EventHub.playerStartedFalling
local playerLanded         = EventHub.playerLanded
local requestToolEquip     = EventHub.RequestToolEquip

-- Config
local SKIP_DELAY      = 40   -- seconds before the Skip button appears
local POST_TP_SETTLE  = 0.3  -- pause after teleport before fading back in

local function getSpawnCFrame()
	return MapConfig.getSpawnCFrame()
end

-- Find the currently equipped glider Tool on the character (if any).
-- Equipped tools are children of Character; tools in Backpack don't count.
local function findEquippedGlider()
	local character = player.Character
	if not character then return nil end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") and CollectionService:HasTag(child, "Glider") then
			return child
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local playerGui  = player:WaitForChild("PlayerGui")
local skipGui    = playerGui:WaitForChild("SkipGui")
local skipButton = skipGui:WaitForChild("SkipButton")
skipGui.Enabled  = false

local function hideButton() skipGui.Enabled = false end
local function showButton() skipGui.Enabled = true  end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local timerThread = nil
local skipping    = false  -- debounce so rapid clicks don't double-fire

local function cancelTimer()
	if timerThread then
		task.cancel(timerThread)
		timerThread = nil
	end
end

---------------------------------------------------------------------------
-- The skip itself
---------------------------------------------------------------------------
local function performSkip()
	if skipping then return end
	skipping = true
	hideButton()
	cancelTimer()

	-- Fade to black before teardown so the player doesn't see the glider
	-- snap off, the fall stop, or the teleport snap.
	ScreenFade:FadeIn()

	-- Stop manual fall control if active. Resume the controller out of any
	-- suspended state too -- the next plane ride needs a clean controller.
	local skydive = SkydiveController.getActive()
	if skydive then
		if skydive:IsFalling()  then skydive:StopFall() end
		if skydive:IsSuspended() then skydive:Resume()  end
	end

	-- Unequip glider via the server bridge so the Tool replicates correctly.
	-- Only fire if a glider is actually equipped (avoid server-side warns).
	local glider = findEquippedGlider()
	if glider then
		requestToolEquip:FireServer("unequip", glider.Name)
	end

	-- Fire playerLanded with a reason string so the cleanup chain runs
	-- (AltitudeGui / ArrowPointerGUI hide, BoundaryConfine stops,
	-- SkyDiveInputDifficulty restores baseline, DivingEffects clean up)
	-- while RespawnAfterLanding + LandingScoreClient check the reason
	-- and skip their work.
	playerLanded:Fire("SkipButtonClicked")

	-- Teleport. Setting CFrame on the local player's HumanoidRootPart from
	-- the client is the established pattern in this codebase
	-- (see RespawnAfterLanding) -- network ownership of the local character
	-- is the client.
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.CFrame = getSpawnCFrame()
		-- Zero residual fall velocity so we don't immediately rocket
		-- away from the spawn pad.
		hrp.AssemblyLinearVelocity  = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
	end

	task.wait(POST_TP_SETTLE)
	ScreenFade:FadeOut()

	skipping = false
end

skipButton.Activated:Connect(performSkip)

---------------------------------------------------------------------------
-- Timer wiring
---------------------------------------------------------------------------
playerStartedFalling.Event:Connect(function()
	cancelTimer()
	hideButton()
	timerThread = task.delay(SKIP_DELAY, function()
		timerThread = nil
		-- Don't show the button if a skip is mid-flight.
		if skipping then return end
		showButton()
	end)
end)

playerLanded.Event:Connect(function()
	cancelTimer()
	hideButton()
end)

-- If the character respawns mid-flight (death, void, manual reset), clean up
-- so the button doesn't get stranded visible from a dead session.
player.CharacterAdded:Connect(function()
	cancelTimer()
	hideButton()
	skipping = false
end)


--]]
