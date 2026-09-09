local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")

local SoundEffects = {}

local container = Instance.new("Folder")
container.Name = "SFX_Container"
container.Parent = SoundService

local residents: { [string]: Sound } = {}

local function isValidId(id: string): boolean
	return type(id) == "string" and id:match("^%d+$") ~= nil
end

local function getResident(id: string): Sound
	local existing = residents[id]
	if existing then
		return existing
	end
	local sound = Instance.new("Sound")
	sound.Name = id
	sound.SoundId = "rbxassetid://" .. id
	sound.Parent = container
	residents[id] = sound
	return sound
end

function SoundEffects.Preload(ids: { string })
	local toLoad = {}
	for _, id in ipairs(ids) do
		if isValidId(id) then
			table.insert(toLoad, getResident(id))
		end
	end
	if #toLoad > 0 then
		ContentProvider:PreloadAsync(toLoad)
	end
end

function SoundEffects.Play(id: string, options: {loop: boolean?, volume: number?}?): Sound?
	if not isValidId(id) then
		warn("[SoundEffects] Skipped invalid sound id: " .. tostring(id))
		return nil
	end

	local opts = options or {}
	local resident = getResident(id)

	if opts.loop == true then
		resident.Looped = true
		resident.Volume = opts.volume or 0.5
		if not resident.IsPlaying then
			resident:Play()
		end
		return resident
	end

	local sound = resident:Clone()
	sound.Looped = false
	sound.Volume = opts.volume or 0.5
	sound.Parent = container
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, 30)
	sound:Play()
	return sound
end

function SoundEffects.Stop(id: string)
	if not isValidId(id) then return end
	local fullId = "rbxassetid://" .. id

	local resident = residents[id]
	if resident and resident.IsPlaying then
		resident:Stop()
	end

	for _, sound in container:GetChildren() do
		if sound:IsA("Sound") and sound ~= resident and sound.SoundId == fullId then
			sound:Stop()
			sound:Destroy()
		end
	end
end

function SoundEffects.StopAll()
	for _, sound in container:GetChildren() do
		if sound:IsA("Sound") then
			sound:Stop()
			if residents[sound.Name] ~= sound then
				sound:Destroy()
			end
		end
	end
end

return SoundEffects
