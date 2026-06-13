-- GliderPreloader
-- Preloads glider meshes/textures and known animation IDs so the first
-- equip of a tool doesn't have a visible delay while assets download.
-- Runs once per client on join.

local ContentProvider  = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")

-- Animation IDs referenced inside scripts (not present as Instances at
-- template time, so PreloadAsync on the folder alone won't catch them).
-- Add any new animation IDs here as you add new gliders / fall states.
local ANIMATION_IDS = {
	"rbxassetid://97430776609730",  -- Umbrella glide anim
	"rbxassetid://72336034066699",  -- Skydive fall anim
	"rbxassetid://98812380648931",  -- balloon
	"rbxassetid://93282766019284", -- copter
	"rbxassetid://98812380648931" -- arrowGlider
}

-- Build the full asset list: every descendant of the Gliders folder
-- (MeshParts, textures, sounds, etc.) plus temporary Animation instances
-- for the IDs above.
local assets = GLIDERS_FOLDER:GetDescendants()

local tempAnims = {}
for _, id in ipairs(ANIMATION_IDS) do
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	table.insert(assets, anim)
	table.insert(tempAnims, anim)
end

-- PreloadAsync yields until each asset is downloaded. Wrapped in a
-- pcall because a single broken asset ID would otherwise kill the
-- whole preload, and the per-asset callback lets us log failures
-- without stopping the rest.
local ok, err = pcall(function()
	ContentProvider:PreloadAsync(assets, function(contentId, status)
		if status == Enum.AssetFetchStatus.Failure then
			warn("[GliderPreloader] failed to preload:", contentId)
		end
	end)
end)

if not ok then
	warn("[GliderPreloader] PreloadAsync error:", err)
end

-- Temp Animation instances were only needed as handles for PreloadAsync.
-- The asset stays cached by ID on the client even after we destroy them.
for _, anim in ipairs(tempAnims) do
	anim:Destroy()
end