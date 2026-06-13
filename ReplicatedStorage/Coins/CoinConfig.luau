--[[
	CoinConfig  (shared — ReplicatedStorage)
	Single source of truth for coin economy constants.
	Both server and client require this to read reward amounts, prices, etc.
]]--

return {
	RingPass  = 5000,
	MAX_COINS = 999_999_999,
}
