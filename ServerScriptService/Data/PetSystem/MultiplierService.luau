--[[
	MultiplierService  (ServerScriptService.Data.PetSystem.MultiplierService)

	Calculates total coin multiplier from equipped pets.
	Additive stacking: 3 pets with 2x each = 1 + 1 + 1 + 1 = 4x
]]

local ServerScriptService = game:GetService("ServerScriptService")
local DataManager = require(ServerScriptService.Data.DataManager)

local MultiplierService = {}

function MultiplierService.GetMultiplier(player: Player): number
	local profile = DataManager.GetProfile(player)
	if not profile then return 1 end

	local total = 1
	for _, petUID in profile.Data.EquippedPets do
		local pet = profile.Data.Pets[petUID]
		if pet and pet.Multiplier then
			total += (pet.Multiplier - 1)
		end
	end
	return total
end

function MultiplierService.PushAttribute(player: Player)
	local total = MultiplierService.GetMultiplier(player)
	player:SetAttribute("PetMultiplier", total)
end

function MultiplierService.Init()
	print("[MultiplierService] Ready")
end

return MultiplierService