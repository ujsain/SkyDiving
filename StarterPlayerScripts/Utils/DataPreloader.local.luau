--[[
	DataPreloader  (StarterPlayerScripts.Utils.DataPreloader)

	Generic client-side asset preloader.
	Add ANY asset you want cached before the player touches it:
	  • UI images     → add the rbxassetid:// string directly
	  • Sounds        → add the rbxassetid:// string directly
	  • Animations    → add the rbxassetid:// string directly
	  • Instances     → add the Instance directly (all descendants are crawled)

	How to add more:
	  1. Drop the asset ID string into the correct category table below.
	  2. That's it — no other code to touch.

	Runs once per client on join. Safe to run in parallel with other loaders.
]]

local ContentProvider = game:GetService("ContentProvider")

------------------------------------------------------------------------
-- 📦 ASSET LISTS  ← add your IDs here
------------------------------------------------------------------------

-- UI image assets (ImageButton, ImageLabel backgrounds, icons, etc.)
local UI_IMAGES = {
	"rbxassetid://80708000588454",  -- HatchBtn  green
	"rbxassetid://78883334682745",  -- HatchBtn  red
	"rbxassetid://75948762340427",  -- GliderShop normal btn
	"rbxassetid://86999912082479",  -- GliderShop not-enough btn
	"rbxassetid://86736444158539" --- Press Button
	-- add more UI images below ↓
}

-- Sound effect asset IDs
local SOUNDS = {
	-- e.g. "rbxassetid://123456789",
}

-- Animation asset IDs
local ANIMATIONS = {
	-- e.g. "rbxassetid://987654321",
}

-- Roblox Instances whose entire descendant tree should be preloaded
-- (MeshParts, textures, sounds inside them are all queued automatically)
local INSTANCE_ROOTS = {
	-- e.g. game:GetService("ReplicatedStorage"):WaitForChild("SomePetModel"),
}

------------------------------------------------------------------------
-- Build the unified asset queue
------------------------------------------------------------------------
local queue = {}

-- Helper: wrap a raw ID string in a temp ImageLabel so
-- ContentProvider can resolve it as an image asset.
local function addImageId(id: string)
	local lbl = Instance.new("ImageLabel")
	lbl.Image = id
	table.insert(queue, lbl)
end

local function addSoundId(id: string)
	local snd = Instance.new("Sound")
	snd.SoundId = id
	table.insert(queue, snd)
end

local function addAnimationId(id: string)
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	table.insert(queue, anim)
end

for _, id in ipairs(UI_IMAGES)   do addImageId(id)     end
for _, id in ipairs(SOUNDS)      do addSoundId(id)     end
for _, id in ipairs(ANIMATIONS)  do addAnimationId(id) end

-- Crawl every Instance root and add its descendants
for _, root in ipairs(INSTANCE_ROOTS) do
	for _, desc in ipairs(root:GetDescendants()) do
		table.insert(queue, desc)
	end
end

------------------------------------------------------------------------
-- Preload
------------------------------------------------------------------------
if #queue == 0 then
	return
end

local ok, err = pcall(function()
	ContentProvider:PreloadAsync(queue, function(contentId, status)
		if status == Enum.AssetFetchStatus.Failure then
			warn("[DataPreloader] failed:", contentId)
		end
	end)
end)

if not ok then
	warn("[DataPreloader] PreloadAsync error:", err)
end

-- Destroy all the temp instances we created as handles
for _, item in ipairs(queue) do
	if not item:IsDescendantOf(game) then
		-- already not in the tree, skip
		continue
	end
	-- Only destroy the temp wrappers we created (ImageLabel, Sound, Animation)
	-- Leave real Instance roots alone
	local isTemp = item:IsA("ImageLabel") or item:IsA("Sound") or item:IsA("Animation")
	if isTemp and item.Parent == nil then
		item:Destroy()
	end
end

print("[DataPreloader] done —", #queue, "assets queued")
