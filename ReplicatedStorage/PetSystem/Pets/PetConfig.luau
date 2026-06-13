--[[
	PetConfig  (ReplicatedStorage.Pets.PetConfig)

	Global pet-system constants. Both server and client read this.
	Change values here — no other files need touching.
]]--

return {
	MAX_PETS     = 50,   -- inventory cap
	MAX_EQUIPPED = 3,    -- max pets following at once

	-- Fusion system
	FUSE_MAX_SACRIFICE    = 5,    -- max pets selectable per fuse
	FUSE_CHANCE_PER_PET   = 20,   -- +20% success per pet (1=20%, 5=100%)
	FUSE_MULTIPLIER_RATE  = 0.15, -- 15% multiplier increase on success
}