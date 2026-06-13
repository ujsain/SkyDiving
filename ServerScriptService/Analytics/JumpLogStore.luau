--[[
	JumpLogStore (ServerScriptService.Analytics.JumpLogStore)

	Buffered DataStore wrapper for per-jump analytics rows.
	Completely separate from ProfileStore — own DataStore ("JumpLogs_v1"),
	own keys ("log_<userId>"). Never touches player profiles.

	API:
	  JumpLogStore.Append(userId, entry)  -- buffer an entry (no yield)
	  JumpLogStore.Flush(userId)          -- write buffer to DataStore (yields)
	  JumpLogStore.FlushAll()
	  JumpLogStore.Get(userId)            -- saved + still-buffered entries
	  JumpLogStore.Print(userId)          -- formatted table in the output
	  JumpLogStore.Wipe(userId)           -- delete one player's log
]]

local DataStoreService = game:GetService("DataStoreService")

local STORE_NAME  = "JumpLogs_v1"
local KEY_PREFIX  = "log_"
local MAX_ENTRIES = 500      -- per player, oldest trimmed first
local MAX_RETRIES = 3

local JumpLogStore = {}

local store
local storeOk = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeOk then
	warn("[JumpLogStore] DataStore unavailable (Studio API access off?) — entries stay in memory only")
end

local buffers: { [number]: { any } } = {}

local function key(userId: number): string
	return KEY_PREFIX .. tostring(userId)
end

function JumpLogStore.Append(userId: number, entry)
	local buf = buffers[userId]
	if not buf then
		buf = {}
		buffers[userId] = buf
	end
	table.insert(buf, entry)
end

function JumpLogStore.Flush(userId: number): boolean
	local buf = buffers[userId]
	if not buf or #buf == 0 then return true end
	if not storeOk then return false end

	local toWrite = buf
	buffers[userId] = {}

	for attempt = 1, MAX_RETRIES do
		local ok, err = pcall(function()
			store:UpdateAsync(key(userId), function(old)
				old = old or {}
				for _, e in ipairs(toWrite) do
					table.insert(old, e)
				end
				while #old > MAX_ENTRIES do
					table.remove(old, 1)
				end
				return old
			end)
		end)
		if ok then return true end
		warn(("[JumpLogStore] Flush failed (attempt %d/%d): %s"):format(attempt, MAX_RETRIES, tostring(err)))
		task.wait(2 ^ attempt)
	end

	-- All retries failed: re-queue at the front so nothing is lost while the server lives.
	local cur = buffers[userId] or {}
	for i = #toWrite, 1, -1 do
		table.insert(cur, 1, toWrite[i])
	end
	buffers[userId] = cur
	return false
end

function JumpLogStore.FlushAll()
	for userId in pairs(buffers) do
		JumpLogStore.Flush(userId)
	end
end

function JumpLogStore.Get(userId: number): { any }
	local saved = {}
	if storeOk then
		local ok, result = pcall(function()
			return store:GetAsync(key(userId))
		end)
		if ok and typeof(result) == "table" then
			saved = result
		end
	end
	for _, e in ipairs(buffers[userId] or {}) do
		table.insert(saved, e)
	end
	return saved
end

function JumpLogStore.Wipe(userId: number)
	buffers[userId] = nil
	if storeOk then
		pcall(function()
			store:RemoveAsync(key(userId))
		end)
	end
end

local function fmtReasons(map): string
	if not map then return "" end
	local parts = {}
	for reason, amt in pairs(map) do
		table.insert(parts, reason .. ":" .. tostring(amt))
	end
	return table.concat(parts, " ")
end

function JumpLogStore.Print(userId: number)
	local entries = JumpLogStore.Get(userId)
	print(("=== JumpLog %d — %d entries ==="):format(userId, #entries))
	print("Jump# | Pets | Glider | Score | Earned | Spent | Reasons | Balance | Plane")
	for _, e in ipairs(entries) do
		if e.type == "Ground" then
			print(("GROUND | - | - | - | %d | %d | %s | %d | -"):format(
				e.earned or 0, e.spent or 0, fmtReasons(e.spendReasons), e.balance or 0))
		else
			print(("%s%s | %s | %s | %s | %d | %d | %s | %d | %s"):format(
				tostring(e.jumpNo or "?"),
				e.aborted and " (aborted)" or "",
				table.concat(e.pets or {}, ", "),
				tostring(e.glider or "?"),
				e.score and tostring(e.score) or "-",
				e.earned or 0,
				e.spent or 0,
				fmtReasons(e.spendReasons),
				e.balance or 0,
				tostring(e.plane or "?")))
		end
	end
end

return JumpLogStore