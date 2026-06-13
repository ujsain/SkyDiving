-- PlayerCollisionHandler
-- Drives PlayerCollisionModule from each player's game "PlayerState"
-- attribute (set server-side by PlayerStateService).
--
-- Rule: while PlayerState == "Landed" the character passes through other
-- players; in EVERY other state collision is normal. World/map collision
-- is never affected.
--
-- NOTE: this keys off the GAME state attribute, NOT the transient
-- Enum.HumanoidStateType.Landed (which only lasts the single impact frame --
-- that was why the first version never visibly did anything).
--
-- Must run on the server -- collision groups are server-authoritative.

local Players             = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerCollisionModule = require(script.PlayerCollisionModule)

PlayerCollisionModule.setup()

-- States in which a character passes through other players (it still collides
-- with the world). Both Idle and Landed are non-colliding, so a player never
-- gets ejected when transitioning between them at spawn.
local NON_COLLIDING_STATES = {
	Idle   = true,
	Landed = true,
}

-- Apply collision for a player based on their CURRENT PlayerState.
local function syncCollision(player)
	local character = player.Character
	if not character then return end
	if NON_COLLIDING_STATES[player:GetAttribute("PlayerState")] then
		PlayerCollisionModule.setLanded(character)
	else
		PlayerCollisionModule.setNormal(character)
	end
end

local function onCharacterAdded(player, character)
	-- Fresh character starts in the normal group; then reflect current state.
	PlayerCollisionModule.registerCharacter(character)
	syncCollision(player)
end

local function onPlayerAdded(player)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)

	-- The actual trigger: react whenever the game's PlayerState flips.
	player:GetAttributeChangedSignal("PlayerState"):Connect(function()
		syncCollision(player)
	end)
end

for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
