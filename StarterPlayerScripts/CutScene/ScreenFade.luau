--[[
	ScreenFade
	Shared client module for fade-to-black / fade-from-black transitions.
	Creates ONE ScreenGui + Frame and reuses it everywhere.

	API:
		ScreenFade:FadeIn(fadeTime?)   -- fade to black, yields until done
		ScreenFade:FadeOut(fadeTime?)   -- fade to clear, yields until done
		ScreenFade:SetBlack()           -- instant black (no tween)
		ScreenFade:SetClear()           -- instant clear (no tween)
]]

local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ScreenFade = {}

local DEFAULT_FADE_TIME = 0.5

-- Lazy-created GUI instances (shared across all callers)
local gui   = nil
local frame = nil

--- Builds the overlay on first use.
local function ensureGui()
	if frame and frame.Parent then return end

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	gui = Instance.new("ScreenGui")
	gui.Name           = "ScreenFadeGui"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn   = false
	gui.DisplayOrder   = 1000
	gui.Parent         = playerGui

	frame = Instance.new("Frame")
	frame.Size                    = UDim2.fromScale(1, 1)
	frame.BackgroundColor3        = Color3.new(0, 0, 0)
	frame.BackgroundTransparency  = 1  -- starts clear
	frame.BorderSizePixel         = 0
	frame.Parent                  = gui
end

--- Tweens to the target transparency and yields until complete.
local function tweenTo(targetTransparency, fadeTime)
	ensureGui()
	local tween = TweenService:Create(
		frame,
		TweenInfo.new(fadeTime or DEFAULT_FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = targetTransparency }
	)
	tween:Play()
	tween.Completed:Wait()
end

--- Fade screen to black. Yields until the tween finishes.
function ScreenFade:FadeIn(fadeTime)
	tweenTo(0, fadeTime)
end

--- Fade screen back to clear. Yields until the tween finishes.
function ScreenFade:FadeOut(fadeTime)
	tweenTo(1, fadeTime)
end

--- Instantly set screen to black (no tween).
function ScreenFade:SetBlack()
	ensureGui()
	frame.BackgroundTransparency = 0
end

--- Instantly set screen to clear (no tween).
function ScreenFade:SetClear()
	ensureGui()
	frame.BackgroundTransparency = 1
end

return ScreenFade