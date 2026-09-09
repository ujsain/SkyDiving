local CollectionService = game:GetService("CollectionService")
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinController = require(ReplicatedStorage:WaitForChild("Coins"):WaitForChild("CoinController"))
local CoinConfig     = require(ReplicatedStorage:WaitForChild("Coins"):WaitForChild("CoinConfig"))
local CoinStringParsor = require(ReplicatedStorage:WaitForChild("Coins"):WaitForChild("CoinStringParsor"))
local GliderConfig   = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GliderConfig"))
local EventHub       = require(ReplicatedStorage:WaitForChild("EventHub"))

local player = Players.LocalPlayer

local COOLDOWN = 2
local cooldowns: { [Model]: boolean } = {}
local allRings: { Model } = {}

local GATE_ATTR = "Tutorial_Skydive_Done"

local function ringsEnabled(): boolean
	return player:GetAttribute(GATE_ATTR) == true
end

local function getRingCoinValue(): number
	local glider = player:GetAttribute("CurrentGlider") or "Umbrella"
	local petMult = player:GetAttribute("PetMultiplier") or 1
	local base = CoinConfig.RingPass or 10
	return math.floor(base * GliderConfig.GetMultiplier(glider) * petMult)
end

local function updateRingUI(ringModel: Model)
	local anchor = ringModel:FindFirstChild("CoinUIAnchor")
	if not anchor then return end
	local billboard = anchor:FindFirstChild("CoinCountUI")
	if not billboard then return end
	local bg = billboard:FindFirstChild("Background")
	if not bg then return end
	local countLabel = bg:FindFirstChild("CoinCount")
	if countLabel then
		countLabel.Text = CoinStringParsor.Format(getRingCoinValue())
	end
end

local function updateAllRingUIs()
	for _, ring in allRings do
		updateRingUI(ring)
	end
end

local function applyVisibility(ringModel: Model, visible: boolean)
	local mesh = ringModel:FindFirstChild("Ring")
	if mesh and mesh:IsA("BasePart") then
		mesh.LocalTransparencyModifier = visible and 0 or 1
	end
	local anchor = ringModel:FindFirstChild("CoinUIAnchor")
	local billboard = anchor and anchor:FindFirstChild("CoinCountUI")
	if billboard and billboard:IsA("BillboardGui") then
		billboard.Enabled = visible
	end
end

local function refreshAllVisibility()
	local visible = ringsEnabled()
	for _, ring in allRings do
		applyVisibility(ring, visible)
	end
end

player:GetAttributeChangedSignal(GATE_ATTR):Connect(refreshAllVisibility)

player:GetAttributeChangedSignal("CurrentGlider"):Connect(function()
	updateAllRingUIs()
end)

player:GetAttributeChangedSignal("PetMultiplier"):Connect(function()
	updateAllRingUIs()
end)

local function connectDetector(ringModel: Model, detector: BasePart)
	detector.Touched:Connect(function(hit)
		if not ringsEnabled() then return end
		local character = player.Character
		if not character then return end
		if not hit:IsDescendantOf(character) then return end
		if cooldowns[ringModel] then return end

		cooldowns[ringModel] = true

		local amount = getRingCoinValue()
		CoinController.PredictAdd(amount, "RingPass")
		EventHub.CoinRemote:FireServer("RingPass", ringModel.Name)
		EventHub.ringPassed:Fire(ringModel)

		task.delay(COOLDOWN, function()
			cooldowns[ringModel] = nil
		end)
	end)
end

local function setupRing(ringModel: Model)
	task.spawn(function()
		local detector = ringModel:WaitForChild("Detector", 30)
		if not detector then
			warn("[RingPassClient] No Detector on", ringModel.Name)
			return
		end

		ringModel:WaitForChild("CoinUIAnchor", 30)

		table.insert(allRings, ringModel)
		updateRingUI(ringModel)
		applyVisibility(ringModel, ringsEnabled())

		connectDetector(ringModel, detector)

		ringModel.ChildAdded:Connect(function(child)
			if child.Name == "CoinUIAnchor" then
				updateRingUI(ringModel)
				applyVisibility(ringModel, ringsEnabled())
			elseif child.Name == "Detector" then
				connectDetector(ringModel, child)
			end
		end)
	end)
end

for _, ring in CollectionService:GetTagged("Ring") do
	setupRing(ring)
end

CollectionService:GetInstanceAddedSignal("Ring"):Connect(setupRing)
