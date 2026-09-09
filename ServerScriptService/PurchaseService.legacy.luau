local MarketplaceService  = game:GetService("MarketplaceService")
local RunService          = game:GetService("RunService")
local Players             = game:GetService("Players")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CoinService  = require(ServerScriptService.Data.CoinService)
local DataManager  = require(ServerScriptService.Data.DataManager)

local TestPurchaseRemote = ReplicatedStorage:WaitForChild("EventHub")
    :WaitForChild("RemoteEvents"):WaitForChild("TestPurchaseRemote")

local PRODUCTS = {
	[3600677772] = { type = "Coins",    amount = 50000  },
	[3600677664] = { type = "Coins",    amount = 200000 },
	[3600678040] = { type = "Trophies", amount = 5    },
	[3600677905] = { type = "Trophies", amount = 25   },
}

local TEST_PRODUCTS = {
    CoinSmall   = { type = "Coins",    amount = 50000  },
    CoinLarge   = { type = "Coins",    amount = 200000 },
    TrophySmall = { type = "Trophies", amount = 5    },
    TrophyLarge = { type = "Trophies", amount = 25   },
}

local function awardItems(player: Player, currencyType: string, amount: number)
    if currencyType == "Coins" then
        CoinService.Add(player, amount, "Purchase")

    elseif currencyType == "Trophies" then
        local profile = DataManager.GetProfile(player)
        if not profile then return end
        profile.Data.Trophies = (profile.Data.Trophies or 0) + amount
        player:SetAttribute("Trophies", profile.Data.Trophies)
    end
end

if RunService:IsStudio() then
    TestPurchaseRemote.OnServerEvent:Connect(function(player, productKey)
        local prod = TEST_PRODUCTS[productKey]
        if not prod then return end
        awardItems(player, prod.type, prod.amount)
        print(string.format("[PurchaseService TEST] +%d %s → %s", prod.amount, prod.type, player.Name))
    end)
end

MarketplaceService.ProcessReceipt = function(receiptInfo)
    local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
    if not player then
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end

    local product = PRODUCTS[receiptInfo.ProductId]
    if product then
        awardItems(player, product.type, product.amount)
    end

    return Enum.ProductPurchaseDecision.PurchaseGranted
end
