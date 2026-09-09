local Players          = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventHub      = require(ReplicatedStorage:WaitForChild("EventHub"))

local player = Players.LocalPlayer
assert(player, "CoinController must be required from the client")

local CoinController = {}

local notifyCallbacks: { (number, string, number) -> () } = {}

function CoinController.Get(): number
	local c = player:GetAttribute("Coins")
	return (typeof(c) == "number") and c or 0
end

function CoinController.OnChanged(callback: (number) -> ()): RBXScriptConnection
	return player:GetAttributeChangedSignal("Coins"):Connect(function()
		callback(CoinController.Get())
	end)
end

function CoinController.OnNotify(callback: (number, string, number) -> ()): RBXScriptConnection
	table.insert(notifyCallbacks, callback)
	return EventHub.CoinRemote.OnClientEvent:Connect(callback)
end

function CoinController.PredictAdd(amount: number, reason: string)
	local predicted = CoinController.Get() + amount
	for _, cb in notifyCallbacks do
		task.spawn(cb, amount, reason, predicted)
	end
end

function CoinController.RequestSpend(amount: number, itemId: string)
	EventHub.CoinRemote:FireServer("spend", amount, itemId)
end

return CoinController
