local ContentProvider  = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GLIDERS_FOLDER = ReplicatedStorage:WaitForChild("Gliders")

local ANIMATION_IDS = {
	"rbxassetid://97430776609730",
	"rbxassetid://72336034066699",
	"rbxassetid://98812380648931",
	"rbxassetid://93282766019284",
	"rbxassetid://98812380648931"
}

local assets = GLIDERS_FOLDER:GetDescendants()

local tempAnims = {}
for _, id in ipairs(ANIMATION_IDS) do
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	table.insert(assets, anim)
	table.insert(tempAnims, anim)
end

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

for _, anim in ipairs(tempAnims) do
	anim:Destroy()
end
