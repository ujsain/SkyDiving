--[[
	DataManager (ServerScriptService.Data.DataManager)

	Single owner of the ProfileStore session lifecycle.
	  - Loads / reconciles / ends profiles
	  - Pushes initial attributes to the Player instance
	  - Exposes GetProfile(player) for other services
	  - Fires ProfileReady so services can react to new players
	  - Contains RecordBestScore (score validation + persistence)
]]--

local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService.Libraries.ProfileStore)
local Template     = require(ServerScriptService.Data.Template)

local DataManager = {}

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------
local Profiles: { [Player]: any } = {}

-- BindableEvent so other services can react when a profile is ready.
local ProfileReadyEvent = Instance.new("BindableEvent")
DataManager.ProfileReady = ProfileReadyEvent.Event  -- :Connect(function(player) end)  NOTE: do NOT pass profile through BindableEvent (cyclic table error)

--------------------------------------------------------------------------------
-- Store
--------------------------------------------------------------------------------
local function GetStoreName(): string
	return RunService:IsStudio() and "Test" or "Live"
end

local PlayerStore = ProfileStore.New(GetStoreName(), Template)

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------
local POSITION_BOUND = 50000

local function isFiniteVector3(v: any): boolean
	if typeof(v) ~= "Vector3" then return false end
	if v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z then return false end
	if math.abs(v.X) > POSITION_BOUND then return false end
	if math.abs(v.Y) > POSITION_BOUND then return false end
	if math.abs(v.Z) > POSITION_BOUND then return false end
	return true
end

--- Push all saved fields onto the Player as attributes so clients can read them.
local function PushAttributes(player: Player, data)
	print("[DataManager] PushAttributes for", player.Name, "TotalScore=", data.TotalScore, "TotalJumps=", data.TotalJumps)
	local mapName = workspace:GetAttribute("ActiveMapName") or ""
	local mapBest = type(data.BestScores) == "table" and data.BestScores[mapName]
	if mapBest then
		local p = mapBest.pos
		if type(p) == "table" and #p == 3 then
			player:SetAttribute("BestScorePos", Vector3.new(p[1], p[2], p[3]))
		end
		player:SetAttribute("BestScore", mapBest.score or 0)
	else
		player:SetAttribute("BestScore", 0)
	end
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("Trophies", data.Trophies)
	player:SetAttribute("TotalScore", data.TotalScore)
	player:SetAttribute("TotalJumps", data.TotalJumps)
	-- Glider fields (added for shop integration)
	player:SetAttribute("CurrentGlider", data.CurrentGlider or "Umbrella")
	player:SetAttribute("OwnedGliders", table.concat(data.OwnedGliders or {"Umbrella"}, ","))
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

--- Return the live profile for a player, or nil.
function DataManager.GetProfile(player: Player)
	return Profiles[player]
end

--- Deduct trophies (for world unlock purchases). Returns true on success.
function DataManager.DeductTrophies(player: Player, amount: number): boolean
	local profile = Profiles[player]
	if not profile then return false end
	if typeof(amount) ~= "number" then return false end
	if amount <= 0 or amount ~= math.floor(amount) then return false end
	if (profile.Data.Trophies or 0) < amount then return false end

	profile.Data.Trophies = profile.Data.Trophies - amount
	player:SetAttribute("Trophies", profile.Data.Trophies)
	return true
end

--- Record a landing score + position. Returns true on a new personal best.
function DataManager.RecordBestScore(player: Player, score: number, position: Vector3): boolean
	local profile = Profiles[player]
	if not profile then return false end

	if typeof(score) ~= "number" then return false end
	if score ~= score then return false end
	if score < 0 or score > 100 then return false end
	if not isFiniteVector3(position) then return false end

	local mapName = workspace:GetAttribute("ActiveMapName") or ""
	if not profile.Data.BestScores then profile.Data.BestScores = {} end
	local mapBest = profile.Data.BestScores[mapName] or { score = 0 }
	if score > (mapBest.score or 0) then
		profile.Data.BestScores[mapName] = {
			score = score,
			pos   = { position.X, position.Y, position.Z },
		}
		player:SetAttribute("BestScorePos", position)
		player:SetAttribute("BestScore",    score)
		return true
	end
	return false
end

--- Record every landing: increment TotalJumps, accumulate TotalScore.
function DataManager.RecordJump(player: Player, score: number)
	print("[DataManager] RecordJump called for", player.Name, "score=", score)
	local profile = Profiles[player]
	if not profile then print("[DataManager] RecordJump: NO PROFILE for", player.Name) return end

	if typeof(score) ~= "number" then return end
	if score ~= score then return end
	if score < 0 or score > 100 then return end

	profile.Data.TotalJumps = (profile.Data.TotalJumps or 0) + 1
	profile.Data.TotalScore = (profile.Data.TotalScore or 0) + score

	player:SetAttribute("TotalJumps", profile.Data.TotalJumps)
	player:SetAttribute("TotalScore", profile.Data.TotalScore)
	print("[DataManager] RecordJump done. TotalScore=", profile.Data.TotalScore, "TotalJumps=", profile.Data.TotalJumps)
end

--------------------------------------------------------------------------------
-- Lifecycle (called once from DataInit)
--------------------------------------------------------------------------------
function DataManager.Init()
	local function PlayerAdded(player: Player)
		local profile = PlayerStore:StartSessionAsync("Player_" .. player.UserId, {
			Cancel = function()
				return player.Parent ~= Players
			end,
		})

		if profile ~= nil then
			print("[DataManager] Profile loaded for", player.Name)
			profile:AddUserId(player.UserId)
			profile:Reconcile()

			profile.OnSessionEnd:Connect(function()
				Profiles[player] = nil
				player:Kick("Data error occurred. Please rejoin.")
			end)

			if player.Parent == Players then
				Profiles[player] = profile
				PushAttributes(player, profile.Data)
				ProfileReadyEvent:Fire(player)
			else
				profile:EndSession()
			end
		else
			player:Kick("Data error occurred. Please rejoin.")
		end
	end

	for _, player in Players:GetPlayers() do
		task.spawn(PlayerAdded, player)
	end
	Players.PlayerAdded:Connect(PlayerAdded)

	Players.PlayerRemoving:Connect(function(player)
		local profile = Profiles[player]
		if not profile then return end
		profile:EndSession()
		Profiles[player] = nil
	end)
end

return DataManager
