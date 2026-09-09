local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ScreenFade = {}

local DEFAULT_FADE_TIME = 0.5

local gui   = nil
local frame = nil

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
	frame.BackgroundTransparency  = 1
	frame.BorderSizePixel         = 0
	frame.Parent                  = gui
end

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

function ScreenFade:FadeIn(fadeTime)
	tweenTo(0, fadeTime)
end

function ScreenFade:FadeOut(fadeTime)
	tweenTo(1, fadeTime)
end

function ScreenFade:SetBlack()
	ensureGui()
	frame.BackgroundTransparency = 0
end

function ScreenFade:SetClear()
	ensureGui()
	frame.BackgroundTransparency = 1
end

return ScreenFade
