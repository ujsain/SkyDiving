local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AltitudeConfig    = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("AltitudeConfig"))
local SkydiveController = require(script.Parent:WaitForChild("SkydiveController"))

local EventHub             = require(ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedFalling = EventHub.playerStartedFalling
local playerStartedGliding = EventHub.playerStartedGliding
local playerLanded         = EventHub.playerLanded

local TIER_MULTIPLIERS = {
    1.00,
    0.85,
    0.7,
    0.68,
}

local state = {
    controller  = nil,
    baseSpeed   = nil,
    baseAccel   = nil,
    currentTier = nil,
    conn        = nil,
}

local function tierForAltitudeMeters(meters)
    local h = AltitudeConfig.HeightValues
    if     meters >= h[3] then return 1
    elseif meters >= h[2] then return 2
    elseif meters >= h[1] then return 3
    else                       return 4
    end
end

local function applyTier(tier)
    local c = state.controller
    if not c or not state.baseSpeed or not state.baseAccel then return end
    local mult = TIER_MULTIPLIERS[tier] or 1
    c.HorizontalSpeed = state.baseSpeed * mult
    c.HorizontalAccel = state.baseAccel * mult
    state.currentTier = tier
end

local function restoreAndClear()
    if state.conn then
        state.conn:Disconnect()
        state.conn = nil
    end
    if state.controller and state.baseSpeed and state.baseAccel then
        state.controller.HorizontalSpeed = state.baseSpeed
        state.controller.HorizontalAccel = state.baseAccel
    end
    state.controller  = nil
    state.baseSpeed   = nil
    state.baseAccel   = nil
    state.currentTier = nil
end

local function startWatching()
    restoreAndClear()

    local ctrl = SkydiveController.getActive()
    if not ctrl or not ctrl.RootPart then return end

    state.controller = ctrl
    state.baseSpeed  = ctrl.HorizontalSpeed
    state.baseAccel  = ctrl.HorizontalAccel

    local startMeters = ctrl.RootPart.Position.Y / AltitudeConfig.StudsPerMeter
    applyTier(tierForAltitudeMeters(startMeters))

    state.conn = RunService.Heartbeat:Connect(function()
        local c = state.controller
        if not c then return end

        if SkydiveController.getActive() ~= c
           or not c.RootPart
           or not c.RootPart.Parent then
            restoreAndClear()
            return
        end

        local meters = c.RootPart.Position.Y / AltitudeConfig.StudsPerMeter
        local tier   = tierForAltitudeMeters(meters)
        if tier ~= state.currentTier then
            applyTier(tier)
        end
    end)
end

playerStartedFalling.Event:Connect(startWatching)
playerStartedGliding.Event:Connect(restoreAndClear)
playerLanded.Event:Connect(restoreAndClear)
