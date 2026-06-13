--[[
	CountdownTimer (class-based)
	Each plane gets its own timer instance via CountdownTimer.new()
	so multiple planes can count down independently.

	No UI is created here -- the timer publishes its current display text
	to a `CountdownText` attribute on the plane Model. Clients render the
	actual 2D HUD (see StarterPlayerScripts.CountdownDisplay).

	Usage:
		local CountdownTimer = require(...)
		local timer = CountdownTimer.new(planeModel)
		timer:onFinished(callback)
		timer:start(5)
		timer:isRunning()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaneConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("PlaneConfig"))
local ATTR_NAME = PlaneConfig.COUNTDOWN_ATTR

local CountdownTimer = {}
CountdownTimer.__index = CountdownTimer

--- Creates a new timer instance bound to a plane Model.
-- The timer writes its display text to the plane's CountdownText attribute.
function CountdownTimer.new(planeModel, defaultSeconds)
	local self = setmetatable({}, CountdownTimer)

	self._plane = planeModel
	self._running = false
	self._finishedCallback = nil
	self._default = defaultSeconds or PlaneConfig.COUNTDOWN_SECONDS

	-- Show the default countdown so the 3D billboard always has a value.
	planeModel:SetAttribute(ATTR_NAME, tostring(self._default))

	return self
end

--- Register a callback for when the countdown reaches zero.
function CountdownTimer:onFinished(callback)
	self._finishedCallback = callback
end

--- Returns true while a countdown is actively ticking.
function CountdownTimer:isRunning()
	return self._running
end

--- Starts a countdown from `seconds` down to 0.
function CountdownTimer:start(seconds)
	if self._running then return end
	self._running = true
	self._cancelled = false

	task.spawn(function()
		for i = seconds, 1, -1 do
			if self._cancelled then
				-- Everyone left; reset to default and bail.
				self._plane:SetAttribute(ATTR_NAME, tostring(self._default))
				self._running = false
				return
			end
			self._plane:SetAttribute(ATTR_NAME, tostring(i))
			task.wait(1)
		end

		-- Check one last time in case cancel came during final wait
		if self._cancelled then
			self._plane:SetAttribute(ATTR_NAME, tostring(self._default))
			self._running = false
			return
		end

		-- Flash "GO!" briefly
		self._plane:SetAttribute(ATTR_NAME, "GO!")
		task.wait(0.4)

		-- Hide the billboard while the cutscene/flight is happening.
		self._plane:SetAttribute(ATTR_NAME, nil)
		self._running = false

		if self._finishedCallback then
			self._finishedCallback()
		end
	end)
end

--- Cancels a running countdown and resets the display to the default.
function CountdownTimer:cancel()
	if self._running then
		self._cancelled = true
	end
end

--- Restores the billboard to the default countdown value.
-- Called by PlaneSystem once the plane is parked and ready again.
function CountdownTimer:resetDisplay()
	self._plane:SetAttribute(ATTR_NAME, tostring(self._default))
end

return CountdownTimer
