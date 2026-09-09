local Players             = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local DataManager  = require(ServerScriptService.Data.DataManager)
local JumpLogStore = require(ServerScriptService.Analytics.JumpLogStore)

local FLUSH_EVERY_ROWS = 5
local JUMP_TIMEOUT     = 300

local JumpTrackerService = {}

local sessions: { [Player]: any } = {}

local function newRow(rowType: string)
	return {
		type = rowType,
		t = os.time(),
		placeId = game.PlaceId,
		earned = 0,
		spent = 0,
		spendReasons = {},
	}
end

local function getSession(player: Player)
	local s = sessions[player]
	if not s then
		s = { ground = newRow("Ground"), jump = nil, jumpNo = nil, rows = 0 }
		sessions[player] = s
	end
	return s
end

local function snapshotPets(player: Player): { string }
	local out = {}
	local profile = DataManager.GetProfile(player)
	if not profile then return out end
	for _, uid in ipairs(profile.Data.EquippedPets or {}) do
		local pet = profile.Data.Pets and profile.Data.Pets[uid]
		if pet then
			table.insert(out, ("%s x%s"):format(tostring(pet.DefId), tostring(pet.Multiplier)))
		end
	end
	return out
end

local function bufferRow(player: Player, row)
	row.balance = player:GetAttribute("Coins") or 0
	JumpLogStore.Append(player.UserId, row)
	local s = sessions[player]
	if s then
		s.rows += 1
		if s.rows >= FLUSH_EVERY_ROWS then
			s.rows = 0
			task.spawn(JumpLogStore.Flush, player.UserId)
		end
	end
end

local function closeGroundIfActive(player: Player, s)
	local g = s.ground
	if g and (g.earned > 0 or g.spent > 0) then
		bufferRow(player, g)
	end
	s.ground = nil
end

local function abortJump(player: Player, s)
	local j = s.jump
	if not j then return end
	j.aborted = true
	j.score = nil
	bufferRow(player, j)
	s.jump = nil
	s.ground = newRow("Ground")
end

function JumpTrackerService.OnCoinEvent(player: Player, delta: number, reason: string?)
	local s = getSession(player)
	local row = s.jump or s.ground
	if not row then
		s.ground = newRow("Ground")
		row = s.ground
	end
	if delta > 0 then
		row.earned += delta
	elseif delta < 0 then
		local amt = -delta
		row.spent += amt
		local r = reason or "?"
		row.spendReasons[r] = (row.spendReasons[r] or 0) + amt
	end
end

function JumpTrackerService.OpenJump(player: Player, planeName: string?)
	local s = getSession(player)

	if s.jump then abortJump(player, s) end

	closeGroundIfActive(player, s)

	if not s.jumpNo then
		local profile = DataManager.GetProfile(player)
		local total = (profile and profile.Data.TotalJumps) or 0
		s.jumpNo = total + 1
	else
		s.jumpNo += 1
	end

	local row = newRow("Jump")
	row.jumpNo = s.jumpNo
	row.pets   = snapshotPets(player)
	row.glider = player:GetAttribute("CurrentGlider") or "Umbrella"
	row.plane  = planeName or "?"
	s.jump = row
end

function JumpTrackerService.CloseJump(player: Player, score: number?)
	local s = sessions[player]
	if not s or not s.jump then
		warn("[JumpTracker] CloseJump with no open jump:", player.Name, "score=", score)
		return
	end
	if typeof(score) == "number" and score == score and score >= 0 and score <= 100 then
		s.jump.score = score
	else
		s.jump.score = nil
	end
	s.jump.aborted = false
	bufferRow(player, s.jump)
	s.jump = nil
	s.ground = newRow("Ground")
end

function JumpTrackerService.Init()
	local function watchCharacter(player: Player, char: Model)
		local hum = char:WaitForChild("Humanoid", 10)
		if hum then
			hum.Died:Connect(function()
				local s = sessions[player]
				if s and s.jump then abortJump(player, s) end
			end)
		end
	end

	local function watchPlayer(player: Player)
		getSession(player)
		player.CharacterAdded:Connect(function(char)
			task.spawn(watchCharacter, player, char)
		end)
		if player.Character then
			task.spawn(watchCharacter, player, player.Character)
		end
	end

	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in ipairs(Players:GetPlayers()) do
		watchPlayer(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local s = sessions[player]
		if s then
			if s.jump then abortJump(player, s) end
			closeGroundIfActive(player, s)
		end
		JumpLogStore.Flush(player.UserId)
		sessions[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(60)
			for player, s in pairs(sessions) do
				if s.jump and (os.time() - s.jump.t) > JUMP_TIMEOUT then
					abortJump(player, s)
				end
			end
		end
	end)

	game:BindToClose(function()
		for player, s in pairs(sessions) do
			if s.jump then abortJump(player, s) end
			closeGroundIfActive(player, s)
		end
		JumpLogStore.FlushAll()
	end)

	print("[JumpTrackerService] Ready")
end

return JumpTrackerService
