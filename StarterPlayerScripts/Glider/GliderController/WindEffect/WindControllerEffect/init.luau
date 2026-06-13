-- WindControllerEffect
-- Wraps WindLines + WindShake into a simple StartWind / StopWind API.
-- Wind runs continuously while the glider is deployed.

local WindControllerEffect = {}

local RunService = game:GetService("RunService")

local WindLines = require(script:WaitForChild("WindLines"))
local WindShake = require(script:WaitForChild("WindShake"))

-- =========================================================
-- TUNABLES
-- =========================================================
local WIND_DIRECTION        = Vector3.new(1, 0, 0.3)
local WIND_SPEED            = 80
local WIND_POWER            = 1
local WIND_LINES_LIFETIME   = 3
local WIND_LINES_SPAWN_RATE = 250
local FADE_DURATION         = 0.6

-- =========================================================
-- INTERNAL STATE
-- =========================================================
local windShakeInitialized = false
local running              = false
local currentPower         = 0
local fadeConnection       = nil

local function cancelFade()
	if fadeConnection then
		fadeConnection:Disconnect()
		fadeConnection = nil
	end
end

local function setShakePower(power)
	currentPower = power
	local s = {
		WindSpeed     = WIND_SPEED,
		WindDirection = WIND_DIRECTION,
		WindPower     = power,
	}
	WindShake:SetDefaultSettings(s)
	WindShake:UpdateAllObjectSettings(s)
end

-- =========================================================
-- PUBLIC: START
-- =========================================================
function WindControllerEffect.StartWind()
	if running then return end
	cancelFade()
	running = true

	WindLines:Init({
		Direction = WIND_DIRECTION,
		Speed     = WIND_SPEED,
		Lifetime  = WIND_LINES_LIFETIME,
		SpawnRate = WIND_LINES_SPAWN_RATE,
	})

	if not windShakeInitialized then
		WindShake:SetDefaultSettings({
			WindSpeed     = WIND_SPEED,
			WindDirection = WIND_DIRECTION,
			WindPower     = WIND_POWER,
		})
		WindShake:Init()
		windShakeInitialized = true
	else
		WindShake:Resume()
	end
	setShakePower(WIND_POWER)
end

-- =========================================================
-- PUBLIC: STOP (soft fade-out)
-- =========================================================
function WindControllerEffect.StopWind()
	if not running then return end
	running = false

	WindLines:StopSpawning()

	cancelFade()
	local startPower = currentPower
	local elapsed    = 0
	fadeConnection = RunService.Heartbeat:Connect(function(dt)
		elapsed = elapsed + dt
		local t = math.clamp(elapsed / FADE_DURATION, 0, 1)
		setShakePower(startPower * (1 - t))
		if t >= 1 then
			cancelFade()
			WindShake:Pause()
		end
	end)
end

-- =========================================================
-- PUBLIC: SET SPAWN RATE
-- Live-update the wind line particle density without re-initing.
-- =========================================================
function WindControllerEffect.SetSpawnRate(rate)
	if running then
		WindLines:SetSpawnRate(rate)
	end
end

-- =========================================================
-- PUBLIC: SET DIRECTION
-- =========================================================
function WindControllerEffect.SetWindDirection(direction)
	if typeof(direction) ~= "Vector3" then
		warn("[WindControllerEffect] SetWindDirection expects a Vector3, got: " .. typeof(direction))
		return
	end
	if direction.Magnitude < 1e-6 then
		warn("[WindControllerEffect] SetWindDirection received a near-zero vector; ignoring.")
		return
	end

	WIND_DIRECTION = direction.Unit
	WindLines.Direction = WIND_DIRECTION
	WindShake:SetDefaultSettings({ WindDirection = WIND_DIRECTION })
	WindShake:UpdateAllObjectSettings({ WindDirection = WIND_DIRECTION })
end

return WindControllerEffect
