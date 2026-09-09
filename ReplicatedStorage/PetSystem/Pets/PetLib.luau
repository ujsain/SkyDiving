local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PetsFolder = ReplicatedStorage:WaitForChild("PetSystem"):WaitForChild("Pets")

local PetLib = {}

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

function PetLib.GetDef(petName: string)
	return defs[petName]
end

function PetLib.GetAll()
	return defs
end

function PetLib.GetModel(petName: string): Model?
	return PetsFolder:FindFirstChild(petName)
end

return PetLib
