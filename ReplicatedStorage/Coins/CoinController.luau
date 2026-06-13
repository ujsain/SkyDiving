--[[
	CoinController  (client — ReplicatedStorage.Coins)

	Client-only API for reading coins and requesting spends.

	Usage from any LocalScript:
	    local CoinController = require(ReplicatedStorage.Coins.CoinController)
	    CoinController.Get()                         -- current balance
	    CoinController.OnChanged(fn)                  -- balance changed
	    CoinController.OnNotify(fn)                   -- reward / spend toast data
	    CoinController.RequestSpend(amount, itemId)   -- asks server to deduct
	    CoinController.PredictAdd(amount, reason)    -- instant local feedback
]]--

local Players          = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventHub      = require(ReplicatedStorage:WaitForChild("EventHub"))

local player = Players.LocalPlayer
assert(player, "CoinController must be required from the client")

local CoinController = {}

-- Registered notify callbacks. OnNotify fires these for BOTH server
-- notifications (via CoinRemote) and local predictions (via PredictAdd).
-- This keeps the CoinDisplayController dead simple — one subscription,
-- instant feedback for predicted events, no double-toast.
local notifyCallbacks: { (number, string, number) -> () } = {}

--------------------------------------------------------------------------------
-- Read API
--------------------------------------------------------------------------------

--- Current coin balance.
function CoinController.Get(): number
	local c = player:GetAttribute("Coins")
	return (typeof(c) == "number") and c or 0
end

--- Subscribe to balance changes (driven by server attribute pushes).
--- Use this for updating the persistent balance number in the HUD.
function CoinController.OnChanged(callback: (number) -> ()): RBXScriptConnection
	return player:GetAttributeChangedSignal("Coins"):Connect(function()
		callback(CoinController.Get())
	end)
end

--- Subscribe to coin notifications.
--- Fires for BOTH server-pushed notifications AND local predictions.
--- Callback: (amount, reason, newBalance).  amount > 0 = earn, < 0 = spend.
function CoinController.OnNotify(callback: (number, string, number) -> ()): RBXScriptConnection
	table.insert(notifyCallbacks, callback)
	return EventHub.CoinRemote.OnClientEvent:Connect(callback)
end

--------------------------------------------------------------------------------
-- Action API
--------------------------------------------------------------------------------

--- Show instant local feedback. Pass the amount directly.
--- Fires all OnNotify callbacks immediately so the toast shows NOW.
--- The server adds coins silently, so no duplicate notification arrives.
function CoinController.PredictAdd(amount: number, reason: string)
	local predicted = CoinController.Get() + amount
	for _, cb in notifyCallbacks do
		task.spawn(cb, amount, reason, predicted)
	end
end

--- Ask the server to deduct coins (e.g. from a shop UI).
--- Server validates; result arrives via OnChanged / OnNotify.
function CoinController.RequestSpend(amount: number, itemId: string)
	EventHub.CoinRemote:FireServer("spend", amount, itemId)
end

return CoinController