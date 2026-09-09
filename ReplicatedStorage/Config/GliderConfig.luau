local GliderConfig = {}

GliderConfig.ShopItems = {
	{ name = "Umbrella",       price = 0,   multiplier = 1  },
	{ name = "GliderBase1",        price = 80000,  multiplier = 1.2  },
	{ name = "Balloon",         price = 450000, multiplier = 1.3  }, 
	{ name = "Copter",    price = 1200000, multiplier = 1.4  },   
	{ name = "GliderBase2",    price = 1800000, multiplier = 1.5  },  
	{ name = "GliderBase3",    price = 5500000, multiplier = 1.6  },  
	{ name = "ArrowGlider",    price = 13000000, multiplier = 1.7  },  
	{ name = "PremiumGlider",  price = 25000000, multiplier = 1.8  },  
}

function GliderConfig.GetItem(itemName: string)
	for _, item in ipairs(GliderConfig.ShopItems) do
		if item.name == itemName then return item end
	end
	return nil
end

function GliderConfig.GetIndex(itemName: string): number?
	for i, item in ipairs(GliderConfig.ShopItems) do
		if item.name == itemName then return i end
	end
	return nil
end

local function setContains(ownedSet: { [string]: boolean }, name: string): boolean
	return ownedSet[name] == true
end

function GliderConfig.IsUnlocked(itemName: string, ownedSet: { [string]: boolean }): boolean
	local idx = GliderConfig.GetIndex(itemName)
	if not idx then return false end
	if idx == 1 then return true end
	local prev = GliderConfig.ShopItems[idx - 1]
	return setContains(ownedSet, prev.name)
end

function GliderConfig.ToOwnedSet(ownedList: { string }): { [string]: boolean }
	local set = {}
	for _, name in ipairs(ownedList) do
		set[name] = true
	end
	return set
end

function GliderConfig.GetMultiplier(gliderName: string): number
	local item = GliderConfig.GetItem(gliderName)
	if not item then return 1 end
	return item.multiplier or 1
end

return GliderConfig
