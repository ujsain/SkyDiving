local ContentProvider = game:GetService("ContentProvider")

local UI_IMAGES = {
	"rbxassetid://80708000588454",
	"rbxassetid://78883334682745",
	"rbxassetid://75948762340427",
	"rbxassetid://86999912082479",
	"rbxassetid://86736444158539"
}

local SOUNDS = {
}

local ANIMATIONS = {
}

local INSTANCE_ROOTS = {
}

local queue = {}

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

for _, root in ipairs(INSTANCE_ROOTS) do
	for _, desc in ipairs(root:GetDescendants()) do
		table.insert(queue, desc)
	end
end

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

for _, item in ipairs(queue) do
	if not item:IsDescendantOf(game) then
		continue
	end
	local isTemp = item:IsA("ImageLabel") or item:IsA("Sound") or item:IsA("Animation")
	if isTemp and item.Parent == nil then
		item:Destroy()
	end
end

print("[DataPreloader] done —", #queue, "assets queued")
