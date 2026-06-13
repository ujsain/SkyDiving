-- PlayerCollisionModule
-- Per-character, per-state player collision control.
--
-- Two collision groups:
--   "Players"        normal -- collides with the world AND with other players
--   "PlayersLanded"  collides with the world, but NOT with any player
--
-- A character is moved into "PlayersLanded" while we want it to pass through
-- other players (game PlayerState == "Landed") and back to "Players" for
-- every other state. Because the world lives in the "Default" group and we
-- never touch Default<->anything, players always collide with the map.
--
-- Collision groups are server-authoritative, so require + drive this from a
-- server Script (see PlayerCollisionHandler).

local PlayerCollisionModule = {}

local PhysicsService = game:GetService("PhysicsService")

local NORMAL_GROUP = "Players"
local LANDED_GROUP = "PlayersLanded"

-- character -> DescendantAdded connection, so late-added parts (accessories,
-- tool handles) join whichever group the character currently wants.
local descendantConns = {}

local isSetup = false

local function safeRegister(name)
	local ok, err = pcall(function()
		PhysicsService:RegisterCollisionGroup(name)
	end)
	if not ok then
		-- Most likely "group already exists" -- harmless.
		warn("[PlayerCollision] register '" .. name .. "': " .. tostring(err))
	end
end

-- Register groups and set the collidable matrix. Idempotent.
function PlayerCollisionModule.setup()
	if isSetup then return end
	isSetup = true

	safeRegister(NORMAL_GROUP)
	safeRegister(LANDED_GROUP)

	-- Normal players collide with each other (default Roblox behaviour).
	PhysicsService:CollisionGroupSetCollidable(NORMAL_GROUP, NORMAL_GROUP, true)
	-- A landed character ignores BOTH normal and other landed players, so it
	-- passes through anyone -- yet still hits the world (Default group, which
	-- we never reconfigure, so Landed<->Default stays collidable).
	PhysicsService:CollisionGroupSetCollidable(LANDED_GROUP, NORMAL_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(LANDED_GROUP, LANDED_GROUP, false)
end

-- Push every BasePart of the character into groupName right now.
local function applyGroup(character, groupName)
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = groupName
		end
	end
end

-- Start managing a character. Begins in the normal group and keeps any
-- future parts in whatever group is currently active (stored as an attribute
-- so the DescendantAdded handler never reads a stale captured value).
function PlayerCollisionModule.registerCharacter(character)
	if not character then return end
	PlayerCollisionModule.setup()

	character:SetAttribute("CollisionGroupTarget", NORMAL_GROUP)
	applyGroup(character, NORMAL_GROUP)

	if descendantConns[character] then
		descendantConns[character]:Disconnect()
	end
	descendantConns[character] = character.DescendantAdded:Connect(function(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = character:GetAttribute("CollisionGroupTarget") or NORMAL_GROUP
		end
	end)

	character.AncestryChanged:Connect(function(_, parent)
		if parent == nil and descendantConns[character] then
			descendantConns[character]:Disconnect()
			descendantConns[character] = nil
		end
	end)
end

-- Switch a character into the no-player-collision (landed) group.
function PlayerCollisionModule.setLanded(character)
	if not character then return end
	if character:GetAttribute("CollisionGroupTarget") == LANDED_GROUP then return end
	character:SetAttribute("CollisionGroupTarget", LANDED_GROUP)
	applyGroup(character, LANDED_GROUP)
end

-- Switch a character back to normal player collision.
function PlayerCollisionModule.setNormal(character)
	if not character then return end
	if character:GetAttribute("CollisionGroupTarget") == NORMAL_GROUP then return end
	character:SetAttribute("CollisionGroupTarget", NORMAL_GROUP)
	applyGroup(character, NORMAL_GROUP)
end

return PlayerCollisionModule
