--[[
	PetRarity  (ReplicatedStorage.PetSystem.PetRarity)

	Shared rarity tiers and colors used across the pet system.
	Single source of truth — edit here, every UI picks it up.
	Rarity is a string key: "Legendary", "Epic", "Rare", "Uncommon", "Common".
]]

local PetRarity = {}

PetRarity.GREEN = Color3.fromRGB(50, 180, 80)
PetRarity.RED   = Color3.fromRGB(200, 60, 60)

PetRarity.TIERS = {
	Legendary = { Color = Color3.fromRGB(170, 85, 255), BackImageId = "rbxassetid://136525681512177" },
	Epic      = { Color = Color3.fromRGB(220, 60, 60),  BackImageId = "rbxassetid://139409355498569" },
	Rare      = { Color = Color3.fromRGB(60, 160, 255), BackImageId = "rbxassetid://99214999831618" },
	Uncommon  = { Color = Color3.fromRGB(80, 200, 80),  BackImageId = "rbxassetid://122512394440092" },
	Common    = { Color = Color3.fromRGB(255, 150, 30), BackImageId = "rbxassetid://102892563484180" },
}

-- Ordered list for any UI that needs to iterate by rank
PetRarity.TIER_ORDER = { "Legendary", "Epic", "Rare", "Uncommon", "Common" }

local DEFAULT_COLOR = Color3.fromRGB(255, 150, 30)

function PetRarity.GetRarityColor(rarityName: string): (string, Color3, string)
	local tier = PetRarity.TIERS[rarityName]
	if tier then
		return rarityName, tier.Color, tier.BackImageId
	end
	return "Common", DEFAULT_COLOR, PetRarity.TIERS.Common.BackImageId
end

return PetRarity
