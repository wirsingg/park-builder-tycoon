--[[
	Robux-Käufe:
	- Inferno Drop (Developer Product): Baurecht inkl. erster Platzierung
	- Special-Coins-Pakete (Developer Products) zum Sofort-Fertigstellen
	- Offline-Tresor (Gamepass): Offline-Einkommen bis 24 Std.
	Ist eine ID in Config noch 0, wird der Kauf in Studio kostenlos ausgeführt (zum Testen).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Remotes = require(Shared.Remotes)

local MonetizationService = {}

local Services
local vaultCache = {} -- [player] = true/false

local function productKeyById(productId)
	for key, id in pairs(Config.Products) do
		if id ~= 0 and id == productId then
			return key
		end
	end
	return nil
end

function MonetizationService.HasVault(player)
	if vaultCache[player] ~= nil then
		return vaultCache[player]
	end
	local id = Config.GamePasses.OfflineVault
	if id == 0 then
		return false
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
	end)
	vaultCache[player] = ok and owns or false
	return vaultCache[player]
end

-- Wirkung eines Produkts anwenden. Gibt true zurück, wenn erfolgreich.
local function grant(player, key)
	local data = Services.DataService.Get(player)
	if not data then
		return false
	end
	if key == "InfernoDrop" then
		data.specials.InfernoDrop = true
		Services.EconomyService.MarkDirty(player)
		Services.EconomyService.Notify(player, "msg_special_bought", Catalog.Name("InfernoDrop", data.lang))
		return true
	end
	for _, pack in ipairs(Config.SpecialCoinPacks) do
		if pack.product == key then
			Services.EconomyService.AddSpecialCoins(player, pack.amount)
			Services.EconomyService.Notify(player, "msg_special_coins_added", pack.amount)
			return true
		end
	end
	return false
end

local function prompt(player, key)
	local id = Config.Products[key]
	if id == nil or id == 0 then
		if RunService:IsStudio() then
			local ok = grant(player, key)
			Services.EconomyService.Notify(player, "msg_studio_free")
			return ok
		end
		Services.EconomyService.Notify(player, "msg_product_missing")
		return false
	end
	MarketplaceService:PromptProductPurchase(player, id)
	return true
end

function MonetizationService.PromptSpecial(player, itemId)
	local def = Catalog.Get(itemId)
	if not def or not def.special then
		return false
	end
	local data = Services.DataService.Get(player)
	if data and data.specials[itemId] then
		return true
	end
	return prompt(player, def.product)
end

function MonetizationService.PromptSpecialCoins(player, packIndex)
	local pack = type(packIndex) == "number" and Config.SpecialCoinPacks[packIndex]
	if not pack then
		return false
	end
	return prompt(player, pack.product)
end

function MonetizationService.PromptVault(player)
	local id = Config.GamePasses.OfflineVault
	if id == 0 then
		if RunService:IsStudio() then
			vaultCache[player] = true
			Services.EconomyService.Notify(player, "msg_studio_free")
			Services.EconomyService.MarkDirty(player)
			return true
		end
		Services.EconomyService.Notify(player, "msg_product_missing")
		return false
	end
	MarketplaceService:PromptGamePassPurchase(player, id)
	return true
end

function MonetizationService.Init(services)
	Services = services
end

function MonetizationService.Start()
	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local data = Services.DataService.Get(player)
		if not data then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		-- Doppelte Gutschrift verhindern
		for _, id in ipairs(data.receipts) do
			if id == receipt.PurchaseId then
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
		local key = productKeyById(receipt.ProductId)
		if not key then
			warn("[Monetization] Unbekanntes Produkt", receipt.ProductId)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok = grant(player, key)
		if not ok then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		table.insert(data.receipts, receipt.PurchaseId)
		while #data.receipts > 50 do
			table.remove(data.receipts, 1)
		end
		if not Services.DataService.Save(player, false) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == Config.GamePasses.OfflineVault then
			vaultCache[player] = true
			Services.EconomyService.MarkDirty(player)
		end
	end)

	Remotes.Get("BuySpecial").OnServerInvoke = function(player, itemId)
		if type(itemId) ~= "string" then
			return false
		end
		return MonetizationService.PromptSpecial(player, itemId)
	end
	Remotes.Get("BuySpecialCoins").OnServerInvoke = function(player, packIndex)
		return MonetizationService.PromptSpecialCoins(player, packIndex)
	end
	Remotes.Get("BuyVault").OnServerInvoke = function(player)
		return MonetizationService.PromptVault(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		vaultCache[player] = nil
	end)
end

return MonetizationService
