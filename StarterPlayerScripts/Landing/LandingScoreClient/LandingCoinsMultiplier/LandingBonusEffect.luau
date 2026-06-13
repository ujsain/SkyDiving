--[[
	LandingBonusEffect
	Plays a coin burst from center screen + a big floating bonus text
	when the landing multiplier awards coins.

	Reuses the existing CoinCollectEffect for the flying coins
	and adds a large "+500" label that scales up and fades out.
]]

local TweenService = game:GetService("TweenService")
local Players      = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinStringParsor = require(ReplicatedStorage:WaitForChild("Coins"):WaitForChild("CoinStringParsor"))

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local CoinCollectEffect = require(
	playerGui:WaitForChild("CurrencyGUI"):WaitForChild("CoinDisplayController"):WaitForChild("CoinCollectEffect")
)

local LandingBonusEffect = {}

--------------------------------------------------------------------------------
-- Config
--------------------------------------------------------------------------------
local BURST_COUNT     = 3     -- number of coin bursts
local BURST_DELAY     = 0.15  -- seconds between bursts
local TEXT_SIZE_START  = 24
local TEXT_SIZE_PEAK   = 48
local TEXT_HOLD        = 1.2  -- seconds the text stays visible
local TEXT_FADE        = 0.5  -- fade out time

--------------------------------------------------------------------------------
-- ScreenGui (created once)
--------------------------------------------------------------------------------
local effectGui: ScreenGui = nil

local function getGui(): ScreenGui
	if effectGui and effectGui.Parent then return effectGui end
	effectGui = Instance.new("ScreenGui")
	effectGui.Name = "LandingBonusEffectGui"
	effectGui.DisplayOrder = 11
	effectGui.IgnoreGuiInset = false
	effectGui.ResetOnSpawn = false
	effectGui.Parent = playerGui
	return effectGui
end

local function getScreenCenter(): Vector2
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		return Vector2.new(vp.X / 2, vp.Y / 2)
	end
	return Vector2.new(400, 300)
end

--------------------------------------------------------------------------------
-- Big floating bonus text
--------------------------------------------------------------------------------
local function showBonusText(amount: number, score: number)
	local gui = getGui()
	local center = getScreenCenter()

	-- Pick color based on score tier
	local color = Color3.fromRGB(80, 255, 80)
	if score >= 100 then
		color = Color3.fromRGB(255, 215, 0)   -- gold
	elseif score >= 70 then
		color = Color3.fromRGB(100, 255, 120) -- bright green
	elseif score >= 40 then
		color = Color3.fromRGB(255, 220, 80)  -- yellow
	end

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(300, 60)
	label.Position = UDim2.fromOffset(center.X, center.Y + 140)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Text = string.format("+%s Coins!", CoinStringParsor.Format(amount))
	label.TextSize = TEXT_SIZE_START
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.5
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextTransparency = 0
	label.Parent = gui

	-- Scale up
	local scaleUp = TweenService:Create(label, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		TextSize = TEXT_SIZE_PEAK,
		Position = UDim2.fromOffset(center.X, center.Y + 120),
	})
	scaleUp:Play()
	scaleUp.Completed:Wait()

	-- Hold
	task.wait(TEXT_HOLD)

	-- Fade out + float up
	local fadeOut = TweenService:Create(label, TweenInfo.new(TEXT_FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Position = UDim2.fromOffset(center.X, center.Y + 60),
	})
	fadeOut:Play()
	fadeOut.Completed:Wait()

	label:Destroy()
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

--- Play the full landing bonus effect: coin bursts + floating text.
function LandingBonusEffect.play(bonus: number, score: number)
	task.spawn(function()
		local center = getScreenCenter()

		-- Fire multiple coin bursts for juiciness
		local bursts = math.clamp(math.ceil(score / 30), 1, BURST_COUNT)
		for i = 1, bursts do
			local offset = Vector2.new(
				math.random(-40, 40),
				math.random(-20, 20)
			)
			CoinCollectEffect.Play(center + offset)
			if i < bursts then
				task.wait(BURST_DELAY)
			end
		end

		-- Floating bonus text
		showBonusText(bonus, score)
	end)
end

return LandingBonusEffect