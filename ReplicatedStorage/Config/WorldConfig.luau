--[[
	WorldConfig (ReplicatedStorage)
	List of all places the Bus can teleport to.
	BusService, WorldUnlockService, and WorldGuiController all read from this.

	Fields per entry:
	  name        string   Display name shown in the World GUI
	  placeId     number   Roblox Place ID to teleport to
	  trophyCost  number   Trophies required to unlock (0 = always free)
	  isDefault   bool?    If true this world is always accessible, no unlock needed
	  imageId     string?  rbxassetid:// thumbnail image for the world card

	To add a new world:
		1. Add an entry below with the correct trophyCost
		2. Done — server + UI pick it up automatically
]]

return {
	{
		name       = "New Zealand - Hobbiton Hills 🍃",
		placeId    = 90298820793955,
		trophyCost = 0,
		isDefault  = true,
		imageId    = "rbxassetid://95626839537635", 
	},
	{
		name       = "Antarctica - Aurora Outpost 🌌",
		placeId    = 110028841685949,
		trophyCost = 6,
		isDefault  = false,
		imageId    = "rbxassetid://95927377607674",  
	},
	{
		name       = "Norway - Tromsø Aurora 🌌",  -- Night sky
		placeId    = 124091042352804,
		trophyCost = 12,
		isDefault  = false,
		imageId    = "rbxassetid://97615291504798",  
	},
}