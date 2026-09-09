local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local player       = Players.LocalPlayer

local PanelView = {}

local OPEN_TWEEN   = TweenInfo.new(0.35, Enum.EasingStyle.Back,  Enum.EasingDirection.Out)
local PULSE_TWEEN  = TweenInfo.new(0.12, Enum.EasingStyle.Quad,  Enum.EasingDirection.Out)
local SETTLE_TWEEN = TweenInfo.new(0.12, Enum.EasingStyle.Quad,  Enum.EasingDirection.In)

local tGui, skyDive
local bottomPanel, bottomMsg, bottomRestPos, bottomRestSize
local rightPanel,  rightMsg,  rightRestPos,  rightRestSize

local function resolveGui(): boolean
	if tGui then return true end
	local playerGui = player:FindFirstChild("PlayerGui")
	if not playerGui then return false end
	tGui = playerGui:FindFirstChild("TutorialGui")
	if not tGui then return false end
	skyDive = tGui:FindFirstChild("SkyDiveTutorial1")
	if not skyDive then return false end

	local bp = skyDive:FindFirstChild("BottomPanel")
	if bp then
		local bi = bp:FindFirstChild("BackImage")
		if bi then bottomMsg = bi:FindFirstChild("Message") end
		bottomRestPos  = bp.Position
		bottomRestSize = bp.Size
	end
	bottomPanel = bp

	local rp = skyDive:FindFirstChild("RightPanel")
	if rp then
		local bi = rp:FindFirstChild("BackImage")
		if bi then rightMsg = bi:FindFirstChild("Message") end
		rightRestPos  = rp.Position
		rightRestSize = rp.Size
	end
	rightPanel = rp

	return bottomPanel ~= nil and rightPanel ~= nil
end

local function tweenOpen(panel, restPos, isRight: boolean)
	local offPos
	if isRight then
		offPos = UDim2.new(restPos.X.Scale + 0.2, restPos.X.Offset, restPos.Y.Scale, restPos.Y.Offset)
	else
		offPos = UDim2.new(restPos.X.Scale, restPos.X.Offset, restPos.Y.Scale + 0.15, restPos.Y.Offset)
	end
	panel.Position = offPos
	TweenService:Create(panel, OPEN_TWEEN, { Position = restPos }):Play()
end

local function tweenTextPulse(panel, restSize)
	local bigSize = UDim2.new(
		restSize.X.Scale * 1.05, restSize.X.Offset,
		restSize.Y.Scale * 1.05, restSize.Y.Offset
	)
	local t1 = TweenService:Create(panel, PULSE_TWEEN,  { Size = bigSize   })
	local t2 = TweenService:Create(panel, SETTLE_TWEEN, { Size = restSize  })
	t1.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then t2:Play() end
	end)
	t1:Play()
end

local function showPanel(panel, msgLabel, restPos, restSize, isRight: boolean, text: string)
	local wasVisible = panel.Visible
	if msgLabel then msgLabel.Text = text end
	panel.Visible = true
	if wasVisible then
		tweenTextPulse(panel, restSize)
	else
		tweenOpen(panel, restPos, isRight)
	end
end

local function hideAll()
	if bottomPanel then bottomPanel.Visible = false end
	if rightPanel  then rightPanel.Visible  = false end
end

function PanelView.show(which: string, text: string)
	if not resolveGui() then return end
	if which == "right" then
		bottomPanel.Visible = false
		showPanel(rightPanel, rightMsg, rightRestPos, rightRestSize, true, text or "")
	else
		rightPanel.Visible = false
		showPanel(bottomPanel, bottomMsg, bottomRestPos, bottomRestSize, false, text or "")
	end
	tGui.Enabled = true
end

function PanelView.hide()
	if not resolveGui() then return end
	hideAll()
	tGui.Enabled = false
end

local namedCache = {}

local function resolveNamed(frameName: string)
	if namedCache[frameName] then return namedCache[frameName] end
	local playerGui = player:FindFirstChild("PlayerGui")
	if not playerGui then return nil end
	local gui = playerGui:FindFirstChild("TutorialGui")
	if not gui then return nil end
	local frame = gui:FindFirstChild(frameName)
	if not frame then return nil end
	local panel = frame:FindFirstChild("RightPanel")
	if not panel then return nil end
	local msg
	local bi = panel:FindFirstChild("BackImage")
	if bi then msg = bi:FindFirstChild("Message") end
	local entry = {
		panel    = panel,
		msg      = msg,
		restPos  = panel.Position,
		restSize = panel.Size,
	}
	namedCache[frameName] = entry
	return entry
end

local function anythingVisible(): boolean
	if bottomPanel and bottomPanel.Visible then return true end
	if rightPanel and rightPanel.Visible then return true end
	for _, entry in pairs(namedCache) do
		if entry.panel and entry.panel.Visible then return true end
	end
	return false
end

function PanelView.showNamed(frameName: string, text: string)
	local entry = resolveNamed(frameName)
	if not entry then return end
	showPanel(entry.panel, entry.msg, entry.restPos, entry.restSize, true, text or "")
	if tGui then tGui.Enabled = true end
end

function PanelView.hideNamed(frameName: string)
	local entry = namedCache[frameName] or resolveNamed(frameName)
	if entry and entry.panel then
		entry.panel.Visible = false
	end
	if tGui and not anythingVisible() then
		tGui.Enabled = false
	end
end

return PanelView
