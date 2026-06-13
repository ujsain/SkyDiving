--[[
    FallDifficulty (LocalScript, StarterPlayerScripts)
    ---------------------------------------------------
    Progressively nerfs SkydiveController horizontal control as the player
    falls through altitude tiers. Lower altitude = harder to steer.

    Tier mapping (driven by AltitudeConfig.HeightValues = {200, 800, 1500, 3000}):

        altitude >= HeightValues[3]  (>=1500m)   -> Tier 1  (full control)
        HeightValues[2]..[3]         (800-1500m) -> Tier 2  (first nerf)
        HeightValues[1]..[2]         (200-800m)  -> Tier 3  (second nerf)
        altitude <  HeightValues[1]  (<200m)     -> Tier 4  (panic zone)

    To tune the difficulty, change TIER_MULTIPLIERS below.
        1.0 = no penalty, 0.0 = no movement at all.
    Each multiplier scales BOTH HorizontalSpeed and HorizontalAccel together
    so the feel stays consistent (a smaller multiplier feels sluggish AND
    slow rather than snappy-but-slow which would feel weird).

    Lifecycle:
        playerStartedFalling -> grab active controller, save baseline, watch tier
        playerStartedGliding -> restore baseline (glider runs its own physics)
        playerLanded         -> restore baseline

    Notes:
      * We mutate controller.HorizontalSpeed / .HorizontalAccel directly.
        These are per-instance (copied from DEFAULTS in SkydiveController.new),
        so we never touch the module-level defaults.
      * Self-heals on character death: if SkydiveController.getActive() swaps
        out from under us, or RootPart vanishes, we drop our state.
      * If the glider is unequipped mid-air, SkydiveController:Resume() lets
        auto-trigger fire StartFall again, which re-fires playerStartedFalling,
        which re-runs this module from the player's current altitude.
]]

local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AltitudeConfig    = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("AltitudeConfig"))
local SkydiveController = require(script.Parent:WaitForChild("SkydiveController"))

local EventHub             = require(ReplicatedStorage:WaitForChild("EventHub"))
local playerStartedFalling = EventHub.playerStartedFalling
local playerStartedGliding = EventHub.playerStartedGliding
local playerLanded         = EventHub.playerLanded

-- ============================== TUNING ==============================
-- Multipliers per altitude band, top -> bottom.
-- Index 1 = highest band (full control), index 4 = lowest band (hardest).
-- Length must equal #HeightValues (4 thresholds yield 4 bands here
-- because we treat "above the top" as the same as the top band).
local TIER_MULTIPLIERS = {
    1.00, -- Tier 1: >= 1500m   full control
    0.85, -- Tier 2: 800-1500m  first nerf
    0.7, -- Tier 3: 200-800m   second nerf
    0.68, -- Tier 4: <  200m    panic zone
}
-- =====================================================================

local state = {
    controller  = nil,
    baseSpeed   = nil,
    baseAccel   = nil,
    currentTier = nil,
    conn        = nil,
}

-- Returns 1..4 given altitude in meters (Y / StudsPerMeter).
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
    -- Restore baseline so the next fall starts unimpaired.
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
    -- Always start clean (in case a prior session leaked).
    restoreAndClear()

    local ctrl = SkydiveController.getActive()
    if not ctrl or not ctrl.RootPart then return end

    state.controller = ctrl
    state.baseSpeed  = ctrl.HorizontalSpeed
    state.baseAccel  = ctrl.HorizontalAccel

    -- Snap to whatever tier we're starting in (e.g. Tier 1 at spawn).
    local startMeters = ctrl.RootPart.Position.Y / AltitudeConfig.StudsPerMeter
    applyTier(tierForAltitudeMeters(startMeters))

    state.conn = RunService.Heartbeat:Connect(function()
        local c = state.controller
        if not c then return end

        -- Self-heal: respawn / death swaps the active controller.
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
