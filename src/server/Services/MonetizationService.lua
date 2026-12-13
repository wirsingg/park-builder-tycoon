--[[
	Robux-Käufe:
	- Inferno Drop (Developer Product): Baurecht inkl. erster Platzierung
	- Special-Coins-Pakete und Park-Coins-Pakete (Developer Products)
	- 2x-Einnahmen-Boost für 30 Min. (Developer Product, stapelbar)
	- Level-Sperre eines Items überspringen (Developer Product, zwei Preisstufen)
	- Gamepasses: Offline-Tresor, Doppelte Coins, Schnellbau, VIP
	Alle Käufe laufen über den offiziellen Roblox-Kaufdialog (zeigt Preis + Bestätigung).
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
local passCache = {} -- [player] = { [passKey] = true/false }
local pendingUnlock = {} -- [player] = itemId, das gerade per Robux freigeschaltet wird

-- Developer-Product-IDs automatisch über den Namen im Creator Dashboard finden (Config.ProductNames)
local resolved = false
local function normName(name)
	return (string.lower(tostring(name)):gsub("[%s%.%-_]", ""))
end

local function resolveProducts()
	local byName = {}
	local ok, err = pcall(function()
		local pages = MarketplaceService:GetDeveloperProductsAsync()
		while true do
			for _, info in ipairs(pages:GetCurrentPage()) do
				local id = info.ProductId or info.DeveloperProductId
				if info.Name and id then
					byName[normName(info.Name)] = id
				end
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	if not ok then
		warn("[Monetization] Produktliste nicht abrufbar:", err)
	end
	local found, missing = 0, {}
	for key, name in pairs(Config.ProductNames or {}) do
		if (Config.Products[key] or 0) == 0 then
			local id = byName[normName(name)]
			if id then
				Config.Products[key] = id
				found = found + 1
			else
				table.insert(missing, name)
			end
		end
	end
	if found > 0 then
		print(("[Monetization] %d Developer Products über den Namen gefunden"):format(found))
	end
	if #missing > 0 and not RunService:IsStudio() then
		warn("[Monetization] Noch nicht angelegt (Creator Dashboard > Monetization > Developer Products): " .. table.concat(missing, ", "))
	end
	resolved = true
end

local function productKeyById(productId)local function productKeyById(productId)
	for key, id in pairs(Config.Products) do
		if id ~= 0 and id == productId then
			return key
		end
	end
	return nil
end

local function passKeyById(passId)
	for key, id in pairs(Config.GamePasses) do
		if id ~= 0 and id == passId then
			return key
		end
	end
	return nil
end

function MonetizationService.HasPass(player, key)
	passCache[player] = passCache[player] or {}
	local cache = passCache[player]
	if cache[key] ~= nil then
		return cache[key]
	end
	local id = Config.GamePasses[key]
	if not id or id == 0 then
		return false
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
	end)
	cache[key] = ok and owns or false
	return cache[key]
end

function MonetizationService.HasVault(player)
	return MonetizationService.HasPass(player, "OfflineVault")
end

function MonetizationService.Passes(player)
	local result = {}
	for key in pairs(Config.GamePasses) do
		result[key] = MonetizationService.HasPass(player, key)
	end
	return result
end

-- Einnahmen-Multiplikator (Gamepasses + laufender Boost)
function MonetizationService.IncomeMultiplier(player, includeBoost)
	local mult = 1
	if MonetizationService.HasPass(player, "DoubleCoins") then
		mult = mult * 2
	end
	if MonetizationService.HasPass(player, "VIP") then
		mult = mult * (1 + Config.VIP_INCOME_BONUS)
	end
	if includeBoost ~= false then
		local data = Services.DataService.Get(player)
		if data and (data.boostUntil or 0) > os.time() then
			mult = mult * Config.BOOST_PRODUCT.multiplier
		end
	end
	return mult
end

-- Wirkung eines Produkts anwenden. Gibt true zurück, wenn erfolgreich.
local function grant(player, key)
	local data = Services.DataService.Get(player)
	if not data then
		return false
	end
	local Economy = Services.EconomyService
	for _, specialId in ipairs({ "InfernoDrop", "ChainTower", "KartTrack" }) do
		local def = Catalog.Get(specialId)
		if def and def.product == key then
			data.specials[specialId] = true
			Economy.MarkDirty(player)
			Economy.Notify(player, "msg_special_bought", Catalog.Name(specialId, data.lang))
			return true
		end
	end
	for _, pack in ipairs(Config.SpecialCoinPacks) do
		if pack.product == key then
			Economy.AddSpecialCoins(player, pack.amount)
			Economy.Notify(player, "msg_special_coins_added", pack.amount)
			return true
		end
	end
	for _, pack in ipairs(Config.CoinPacks) do
		if pack.product == key then
			data.coins = data.coins + pack.amount -- nicht als "verdient" zählen
			Economy.MarkDirty(player)
			Economy.Notify(player, "msg_coins_added", pack.amount)
			return true
		end
	end
	if key == Config.BOOST_PRODUCT.product then
		local now = os.time()
		data.boostUntil = math.max(data.boostUntil or 0, now) + Config.BOOST_PRODUCT.minutes * 60
		Economy.MarkDirty(player)
		Economy.Notify(player, "msg_boost_on", Config.BOOST_PRODUCT.minutes)
		return true
	end
	if key == "KartEngineMax" then
		data.kart = data.kart or { engine = "E1", tire = "T1", skin = "Red", owned = {} }
		data.kart.owned = data.kart.owned or {}
		data.kart.owned.E4 = true
		data.kart.engine = "E4"
		Economy.MarkDirty(player)
		Economy.Notify(player, "msg_kart_bought")
		return true
	end
	for _, m in ipairs(Config.Mascots) do
		if m.product == key then
			data.mascots = data.mascots or {}
			data.mascots[m.id] = true
			data.activeMascot = m.id
			Economy.MarkDirty(player)
			Economy.Notify(player, "msg_mascot_unlocked", Catalog.Name(m.id, data.lang))
			if Services.MascotService then
				Services.MascotService.Refresh(player)
			end
			return true
		end
	end
	for tier, info in pairs(Config.PlotTiers) do
		if info.product == key then
			if Services.LandService then
				Services.LandService.GrantTier(player, tier)
			end
			return true
		end
	end
	for _, u in ipairs(Config.UnlockProducts) do
		if u.product == key then
			local itemId = pendingUnlock[player]
			pendingUnlock[player] = nil
			if itemId and Catalog.Get(itemId) then
				data.unlocked[itemId] = true
				Economy.MarkDirty(player)
				Economy.Notify(player, "msg_unlocked", Catalog.Name(itemId, data.lang))
			else
				-- Kauf kam ohne gemerktes Item an (z. B. nach Rejoin): Park-Level geben
				Economy.AddReputation(player, Config.UNLOCK_FALLBACK_LEVEL)
				Economy.Notify(player, "msg_unlock_fallback", Config.UNLOCK_FALLBACK_LEVEL)
			end
			return true
		end
	end
	return false
end

local function prompt(player, key)
	local id = Config.Products[key]
	if (id == nil or id == 0) and not resolved then
		-- Produktliste wird gerade noch geladen
		local started = os.clock()
		while not resolved and os.clock() - started < 6 do
			task.wait(0.2)
		end
		id = Config.Products[key]
	end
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

function MonetizationService.PromptCoins(player, packIndex)
	local pack = type(packIndex) == "number" and Config.CoinPacks[packIndex]
	if not pack then
		return false
	end
	return prompt(player, pack.product)
end

function MonetizationService.PromptMascot(player, mascotId)
	local info = Config.MascotInfo(mascotId)
	if not info or not info.product then
		return false
	end
	return prompt(player, info.product)
end

-- Grundstücksgröße (Groß/Riesig) mit Robux kaufen
function MonetizationService.PromptPlotTier(player, tier)
	local info = Config.PlotTiers[tier]
	if not info or not info.product then
		return false
	end
	return prompt(player, info.product)
end

function MonetizationService.PromptProduct(player, key)
	return prompt(player, key)
end

function MonetizationService.PromptBoost(player)
	return prompt(player, Config.BOOST_PRODUCT.product)
end

function MonetizationService.PromptUnlock(player, itemId)
	local def = type(itemId) == "string" and Catalog.Get(itemId)
	local data = Services.DataService.Get(player)
	if not def or not data or def.category == "system" then
		return false
	end
	if data.reputation >= def.rep or data.unlocked[itemId] then
		return true
	end
	pendingUnlock[player] = itemId
	return prompt(player, Config.UnlockProductFor(def.rep).product)
end

function MonetizationService.PromptPass(player, key)
	local id = type(key) == "string" and Config.GamePasses[key]
	if id == nil then
		return false
	end
	if MonetizationService.HasPass(player, key) then
		return true
	end
	if id == 0 then
		if RunService:IsStudio() then
			passCache[player] = passCache[player] or {}
			passCache[player][key] = true
			Services.EconomyService.Notify(player, "msg_studio_free")
			Services.EconomyService.Notify(player, "msg_pass_on", key)
			Services.EconomyService.MarkDirty(player)
			return true
		end
		Services.EconomyService.Notify(player, "msg_product_missing")
		return false
	end
	MarketplaceService:PromptGamePassPurchase(player, id)
	return true
end

function MonetizationService.PromptVault(player)
	return MonetizationService.PromptPass(player, "OfflineVault")
end

-- VIP: +1 Special Coin pro Tag
local function checkVipBonus(player)
	local data = Services.DataService.Get(player)
	if not data or not MonetizationService.HasPass(player, "VIP") then
		return
	end
	local day = math.floor(os.time() / 86400)
	if (data.lastVipBonus or 0) < day then
		data.lastVipBonus = day
		Services.EconomyService.AddSpecialCoins(player, Config.VIP_DAILY_SPECIAL)
		Services.EconomyService.Notify(player, "msg_vip_daily", Config.VIP_DAILY_SPECIAL)
	end
end

function MonetizationService.Init(services)
	Services = services
end

function MonetizationService.Start()
	task.spawn(resolveProducts)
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
		local key = passKeyById(passId)
		if purchased and key then
			passCache[player] = passCache[player] or {}
			passCache[player][key] = true
			Services.EconomyService.Notify(player, "msg_pass_on", key)
			Services.EconomyService.MarkDirty(player)
			checkVipBonus(player)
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
	Remotes.Get("BuyCoins").OnServerInvoke = function(player, packIndex)
		return MonetizationService.PromptCoins(player, packIndex)
	end
	Remotes.Get("BuyBoost").OnServerInvoke = function(player)
		return MonetizationService.PromptBoost(player)
	end
	Remotes.Get("BuyUnlock").OnServerInvoke = function(player, itemId)
		return MonetizationService.PromptUnlock(player, itemId)
	end
	Remotes.Get("BuyPass").OnServerInvoke = function(player, key)
		return MonetizationService.PromptPass(player, key)
	end
	Remotes.Get("BuyVault").OnServerInvoke = function(player)
		return MonetizationService.PromptVault(player)
	end

	-- VIP-Tagesbonus prüfen, Boost-Ende melden
	task.spawn(function()
		local boostWasOn = {}
		while true do
			task.wait(30)
			for _, player in ipairs(Players:GetPlayers()) do
				checkVipBonus(player)
				local data = Services.DataService.Get(player)
				if data then
					local on = (data.boostUntil or 0) > os.time()
					if boostWasOn[player] and not on then
						Services.EconomyService.Notify(player, "msg_boost_off")
						Services.EconomyService.MarkDirty(player)
					end
					boostWasOn[player] = on
				end
			end
			for player in pairs(boostWasOn) do
				if not player.Parent then
					boostWasOn[player] = nil
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		passCache[player] = nil
		pendingUnlock[player] = nil
	end)
end

return MonetizationService
