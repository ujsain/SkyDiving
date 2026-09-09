local Players             = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerCollisionModule = require(script.PlayerCollisionModule)

PlayerCollisionModule.setup()

local NON_COLLIDING_STATES = {
	Idle   = true,
	Landed = true,
}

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

	player:GetAttributeChangedSignal("PlayerState"):Connect(function()
		syncCollision(player)
	end)
end

for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
