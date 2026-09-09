local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaneConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))
local ATTR_NAME = PlaneConfig.COUNTDOWN_ATTR

local CountdownTimer = {}
CountdownTimer.__index = CountdownTimer

function CountdownTimer.new(planeModel, defaultSeconds)
	local self = setmetatable({}, CountdownTimer)

	self._plane = planeModel
	self._running = false
	self._finishedCallback = nil
	self._default = defaultSeconds or PlaneConfig.COUNTDOWN_SECONDS

	planeModel:SetAttribute(ATTR_NAME, tostring(self._default))

	return self
end

function CountdownTimer:onFinished(callback)
	self._finishedCallback = callback
end

function CountdownTimer:isRunning()
	return self._running
end

function CountdownTimer:start(seconds)
	if self._running then return end
	self._running = true
	self._cancelled = false

	task.spawn(function()
		for i = seconds, 1, -1 do
			if self._cancelled then
				self._plane:SetAttribute(ATTR_NAME, tostring(self._default))
				self._running = false
				return
			end
			self._plane:SetAttribute(ATTR_NAME, tostring(i))
			task.wait(1)
		end

		if self._cancelled then
			self._plane:SetAttribute(ATTR_NAME, tostring(self._default))
			self._running = false
			return
		end

		self._plane:SetAttribute(ATTR_NAME, "GO!")
		task.wait(0.4)

		self._plane:SetAttribute(ATTR_NAME, nil)
		self._running = false

		if self._finishedCallback then
			self._finishedCallback()
		end
	end)
end

function CountdownTimer:cancel()
	if self._running then
		self._cancelled = true
	end
end

function CountdownTimer:resetDisplay()
	self._plane:SetAttribute(ATTR_NAME, tostring(self._default))
end

return CountdownTimer
