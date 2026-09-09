local PlayerCollisionModule = {}

local PhysicsService = game:GetService("PhysicsService")

local NORMAL_GROUP = "Players"
local LANDED_GROUP = "PlayersLanded"

local descendantConns = {}

local isSetup = false

local function safeRegister(name)
	local ok, err = pcall(function()
		PhysicsService:RegisterCollisionGroup(name)
	end)
	if not ok then
		warn("[PlayerCollision] register '" .. name .. "': " .. tostring(err))
	end
end

function PlayerCollisionModule.setup()
	if isSetup then return end
	isSetup = true

	safeRegister(NORMAL_GROUP)
	safeRegister(LANDED_GROUP)

	PhysicsService:CollisionGroupSetCollidable(NORMAL_GROUP, NORMAL_GROUP, true)
	PhysicsService:CollisionGroupSetCollidable(LANDED_GROUP, NORMAL_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(LANDED_GROUP, LANDED_GROUP, false)
end

local function applyGroup(character, groupName)
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = groupName
		end
	end
end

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

function PlayerCollisionModule.setLanded(character)
	if not character then return end
	if character:GetAttribute("CollisionGroupTarget") == LANDED_GROUP then return end
	character:SetAttribute("CollisionGroupTarget", LANDED_GROUP)
	applyGroup(character, LANDED_GROUP)
end

function PlayerCollisionModule.setNormal(character)
	if not character then return end
	if character:GetAttribute("CollisionGroupTarget") == NORMAL_GROUP then return end
	character:SetAttribute("CollisionGroupTarget", NORMAL_GROUP)
	applyGroup(character, NORMAL_GROUP)
end

return PlayerCollisionModule
