--[[
	PetLib  (ReplicatedStorage.Pets.PetLib)

	Reads pet definitions from the Model instances in ReplicatedStorage.Pets.
	No hardcoded config — add a new pet by placing a model with
	Multiplier1 (StringValue), Rarity (StringValue), etc.

	Usage:
	    local PetLib = require(ReplicatedStorage.Pets.PetLib)
	    local def   = PetLib.GetDef("Bear")   -- { Name, Multiplier, Rarity, ... }
	    local all   = PetLib.GetAll()           -- { [name] = def, ... }
]]--

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PetsFolder = ReplicatedStorage:WaitForChild("PetSystem"):WaitForChild("Pets")

local PetLib = {}

--- Cache built once at require-time. Models don't change at runtime.
local defs: { [string]: any } = {}

local function buildCache()
	for _, model in PetsFolder:GetChildren() do
		if model:IsA("Model") then
			local multVal  = model:FindFirstChild("Multiplier1")
			local rarVal   = model:FindFirstChild("Rarity")
			local maxMult  = model:FindFirstChild("MaxMultipler")

			local imgLabel = model:FindFirstChildWhichIsA("ImageLabel", true)
			local faceVal  = model:FindFirstChild("FaceAngle")
			defs[model.Name] = {
				Name          = model.Name,
				Multiplier    = multVal and tonumber(multVal.Value) or 1,
				Rarity        = rarVal  and rarVal.Value or "Common",
				ImageId       = imgLabel and imgLabel.Image or "",
				MaxMultiplier = maxMult and tonumber(maxMult.Value) or 999,
				FaceAngle     = faceVal and tonumber(faceVal.Value) or -180,
			}
		end
	end
end

buildCache()

--- Return the definition table for a single pet, or nil.
function PetLib.GetDef(petName: string)
	return defs[petName]
end

--- Return the full { [name] = def } dictionary.
function PetLib.GetAll()
	return defs
end

--- Return the Model instance (for cloning into workspace).
function PetLib.GetModel(petName: string): Model?
	return PetsFolder:FindFirstChild(petName)
end

return PetLib
