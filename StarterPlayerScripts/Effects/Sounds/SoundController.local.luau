local SoundEffects = require(script.Parent.SoundEffects)
local EventHub = require(game.ReplicatedStorage.EventHub)
local CoinController = require(game.ReplicatedStorage.Coins.CoinController)

local FallLandSound   = "74193563174268"
local GoodLandSound   = "99251223573514"
local FallingSound    = "85560458362934"
local GlidingSound    = "91862657193779"
local CoinSound       = "137343690775262"
local BackgroundMusic = "87574597539637"

task.spawn(function()
	SoundEffects.Preload({
		FallLandSound, GoodLandSound, FallingSound,
		GlidingSound, CoinSound, BackgroundMusic,
	})
end)

EventHub.showLandingScore.Event:Connect(function(score)
	if score == 0 then
		SoundEffects.Play(FallLandSound)
	else
		SoundEffects.Play(GoodLandSound , {volume = 3})
	end
	
	SoundEffects.Stop(GlidingSound)
	SoundEffects.Stop(FallingSound)
end)

EventHub.playerStartedFalling.Event:Connect(function()
	SoundEffects.Play(FallingSound, {volume = 0.25, loop = true})
end)

EventHub.playerStartedGliding.Event:Connect(function()
	SoundEffects.Play(GlidingSound, {volume = 1, loop = true})
	SoundEffects.Stop(FallingSound)
end)

local COIN_SOUND_COOLDOWN = 0.15
local lastCoinSound = 0
CoinController.OnNotify(function(amount, reason)
	if reason == "RingPass" and amount and amount > 0 then
		local now = os.clock()
		if now - lastCoinSound >= COIN_SOUND_COOLDOWN then
			lastCoinSound = now
			SoundEffects.Play(CoinSound, {volume = 0.7})
		end
	end
end)

SoundEffects.Play(BackgroundMusic, {loop = true, volume = 0.5})
