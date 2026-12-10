--[[
	Park-Coins, Ruf, Offline-Einkommen und Gutschriften für abwesende Besitzer.
	Schickt den Spielerzustand gebündelt an den Client.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Remotes = require(Shared.Remotes)

local EconomyService = {}

local Services
local dirty = {} -- [player] = true
local pendingCredits = {} -- [userId] = Coins, die noch in den Pending-Store müssen

function EconomyService.BuildState(player)
	local data = Services.DataService.Get(player)
	if not data then
		return nil
	end
	local plot = Services.PlotService.GetPlotOfPlayer(player)
	return {
		coins = data.coins,
		specialCoins = data.specialCoins,
		smileysGood = data.smileysGood,
		smileysBad = data.smileysBad,
		reputation = data.reputation,
		levelProgress = data.levelProgress or 0,
		settings = data.settings,
		lang = data.lang,
		plotIndex = plot and plot.index or 0,
		specials = data.specials,
		specialPlacements = data.specialPlacements,
		favorites = data.favorites,
		rating = plot and plot.rating or 0,
		guests = plot and plot.model:GetAttribute("GuestCount") or 0,
		wellbeing = plot and plot.model:GetAttribute("Wellbeing") or 100,
		litter = plot and plot.model:GetAttribute("Litter") or 0,
		hasVault = Services.MonetizationService.HasVault(player),
		passes = Services.MonetizationService.Passes(player),
		boostUntil = data.boostUntil or 0,
		serverTime = os.time(),
		unlocked = data.unlocked,
		mascots = data.mascots,
		kart = data.kart,
		activeMascot = data.activeMascot or "",
		savingEnabled = Services.DataService.Enabled,
		plotTier = plot and plot.tier or "",
		maxTier = data.maxTier or "S",
		stashCount = type(data.stash) == "table" and #data.stash or 0,
		itemCount = #data.items,
		savedParks = Services.LandService.SavedSummary(data),
	}
end

function EconomyService.MarkDirty(player)
	dirty[player] = true
end

function EconomyService.Notify(player, key, ...)
	Remotes.Get("Notify"):FireClient(player, key, ...)
end

function EconomyService.AddCoins(player, amount)
	local data = Services.DataService.Get(player)
	if not data then
		return false
	end
	data.coins = math.max(0, math.floor(data.coins + amount))
	if amount > 0 then
		data.stats.earned = (data.stats.earned or 0) + amount
	end
	EconomyService.MarkDirty(player)
	return true
end

function EconomyService.TrySpend(player, amount)
	local data = Services.DataService.Get(player)
	if not data or data.coins < amount then
		return false
	end
	data.coins = data.coins - amount
	EconomyService.MarkDirty(player)
	return true
end

function EconomyService.AddSpecialCoins(player, amount)
	local data = Services.DataService.Get(player)
	if not data then
		return false
	end
	-- auf halbe Coins runden
	data.specialCoins = math.max(0, math.floor((data.specialCoins + amount) * 2 + 0.5) / 2)
	EconomyService.MarkDirty(player)
	return true
end

function EconomyService.TrySpendSpecial(player, amount)
	local data = Services.DataService.Get(player)
	if not data or data.specialCoins < amount then
		return false
	end
	data.specialCoins = data.specialCoins - amount
	EconomyService.MarkDirty(player)
	return true
end

-- Gast verlässt den Park: zufrieden (+1 😊) oder unzufrieden (+1 😞)
function EconomyService.AddSmiley(player, good)
	local data = Services.DataService.Get(player)
	if not data then
		return
	end
	if good then
		data.smileysGood = data.smileysGood + 1
		if data.smileysGood >= Config.SMILEYS_PER_REWARD then
			data.smileysGood = data.smileysGood - Config.SMILEYS_PER_REWARD
			EconomyService.AddSpecialCoins(player, Config.SMILEY_REWARD)
			EconomyService.Notify(player, "msg_smiley_bonus")
		end
	else
		data.smileysBad = data.smileysBad + 1
		if data.smileysBad >= Config.SMILEYS_PER_PENALTY then
			data.smileysBad = data.smileysBad - Config.SMILEYS_PER_PENALTY
			EconomyService.AddSpecialCoins(player, -Config.SMILEY_PENALTY)
			EconomyService.Notify(player, "msg_smiley_penalty")
		end
	end
	EconomyService.MarkDirty(player)
end

-- Einnahmen aus Tickets und Essen bringen Park-Level-Fortschritt
function EconomyService.AddLevelProgress(player, coins)
	local data = Services.DataService.Get(player)
	if not data or coins <= 0 then
		return
	end
	data.levelProgress = (data.levelProgress or 0) + coins
	local gained = 0
	while data.levelProgress >= Config.CoinsForNextLevel(data.reputation) do
		data.levelProgress = data.levelProgress - Config.CoinsForNextLevel(data.reputation)
		data.reputation = data.reputation + 1
		gained = gained + 1
	end
	if gained > 0 then
		EconomyService.Notify(player, "msg_rep_up", gained)
	end
	EconomyService.MarkDirty(player)
end

function EconomyService.AddReputation(player, amount)
	local data = Services.DataService.Get(player)
	if not data then
		return
	end
	data.reputation = math.max(0, data.reputation + amount)
	EconomyService.MarkDirty(player)
end

-- Einnahmen eines Parks: lebender Besitzer bekommt sie direkt, sonst später über den Pending-Store
function EconomyService.CreditOwner(plot, amount, fromVisitor)
	if amount <= 0 or plot.ownerUserId == 0 then
		return
	end
	if plot.ownerPlayer and plot.ownerPlayer.Parent then
		amount = math.floor(amount * Services.MonetizationService.IncomeMultiplier(plot.ownerPlayer) + 0.5)
		EconomyService.AddCoins(plot.ownerPlayer, amount)
		EconomyService.AddLevelProgress(plot.ownerPlayer, amount)
		if fromVisitor then
			EconomyService.Notify(plot.ownerPlayer, "msg_visitor_paid", amount)
		end
		return
	end
	-- Besitzer nicht in diesem Server (Besuchskopie): nur Besucher-Tickets werden gutgeschrieben
	if fromVisitor then
		local owner = Players:GetPlayerByUserId(plot.ownerUserId)
		if owner then
			amount = math.floor(amount * Services.MonetizationService.IncomeMultiplier(owner) + 0.5)
			EconomyService.AddCoins(owner, amount)
			EconomyService.AddLevelProgress(owner, amount)
			EconomyService.Notify(owner, "msg_visitor_paid", amount)
		else
			pendingCredits[plot.ownerUserId] = (pendingCredits[plot.ownerUserId] or 0) + amount
		end
	end
end

-- Geschätztes Online-Einkommen pro Minute für eine Item-Liste (nur fertige Attraktionen)
local function incomePerMinute(items, rating, atTime)
	local total = 0
	for _, item in ipairs(items) do
		if (item.finishAt or 0) <= atTime then
			local def = Catalog.Get(item.id)
			if def and def.category == "ride" then
				total = total + def.ticket * def.capacity * 0.15
			elseif def and def.category == "stall" then
				total = total + def.price * 0.8
			end
		end
	end
	return total * (0.5 + rating / 200)
end
EconomyService.IncomePerMinute = incomePerMinute

-- Beim Login: Offline-Einkommen berechnen und gutschreiben
function EconomyService.ApplyOffline(player, data, plot)
	local now = os.time()
	local last = data.lastOnline or 0
	if last <= 0 then
		return nil
	end
	local away = now - last
	if away < Config.OFFLINE_MIN_SECONDS then
		return nil
	end
	local hasVault = Services.MonetizationService.HasVault(player)
	local capHours = hasVault and Config.OFFLINE_CAP_HOURS_VAULT or Config.OFFLINE_CAP_HOURS
	local capSeconds = capHours * 3600
	local counted = math.min(away, capSeconds)
	local rating = plot and plot.rating or 0

	-- Attraktionen, die erst während der Abwesenheit fertig wurden, zählen nur anteilig
	local coins = 0
	local windowStart = last
	local windowEnd = last + counted
	for _, item in ipairs(data.items) do
		local def = Catalog.Get(item.id)
		if def and (def.category == "ride" or def.category == "stall") then
			local activeFrom = math.max(windowStart, item.finishAt or 0)
			local activeSeconds = math.max(0, windowEnd - activeFrom)
			if activeSeconds > 0 then
				local perMinute = incomePerMinute({ { id = item.id, finishAt = 0 } }, rating, now)
				coins = coins + perMinute * (activeSeconds / 60)
			end
		end
	end
	coins = math.floor(coins * Config.OFFLINE_RATE * Services.MonetizationService.IncomeMultiplier(player, false))
	local rep = 0
	if coins > 0 then
		rep = math.floor(counted / 600)
	end
	if coins > 0 then
		data.coins = data.coins + coins
		data.stats.earned = (data.stats.earned or 0) + coins
	end
	data.reputation = data.reputation + rep
	return {
		seconds = away,
		countedSeconds = counted,
		coins = coins,
		rep = rep,
		capHours = capHours,
		hasVault = hasVault,
	}
end

-- Besucher-Tickets aus anderen Servern abholen
function EconomyService.ClaimPendingFor(player)
	local amount = Services.DataService.ClaimPending(player.UserId)
	if amount > 0 then
		EconomyService.AddCoins(player, amount)
		EconomyService.Notify(player, "msg_pending", amount)
	end
end

function EconomyService.Init(services)
	Services = services
end

function EconomyService.Start()
	Remotes.Get("GetState").OnServerInvoke = function(player)
		return EconomyService.BuildState(player)
	end
	-- Ton-Einstellungen speichern
	Remotes.Get("SaveSettings").OnServerInvoke = function(player, settings)
		local data = Services.DataService.Get(player)
		if not data or type(settings) ~= "table" then
			return false
		end
		data.settings = data.settings or {}
		for _, key in ipairs({ "music", "rides", "effects" }) do
			local v = settings[key]
			if type(v) == "number" and v == v then
				data.settings[key] = math.clamp(math.floor(v + 0.5), 0, 100)
			end
		end
		return true
	end

	-- Zustand gebündelt senden
	task.spawn(function()
		while true do
			task.wait(0.25)
			for player in pairs(dirty) do
				dirty[player] = nil
				if player.Parent then
					local state = EconomyService.BuildState(player)
					if state then
						Remotes.Get("State"):FireClient(player, state)
					end
				end
			end
		end
	end)

	-- Gutschriften für abwesende Besitzer wegschreiben, eigene abholen
	task.spawn(function()
		while true do
			task.wait(Config.PENDING_FLUSH_SECONDS)
			local batch = pendingCredits
			pendingCredits = {}
			for userId, amount in pairs(batch) do
				Services.DataService.AddPending(userId, amount)
			end
			for _, player in ipairs(Players:GetPlayers()) do
				if Services.DataService.Get(player) then
					EconomyService.ClaimPendingFor(player)
				end
			end
		end
	end)

	game:BindToClose(function()
		for userId, amount in pairs(pendingCredits) do
			Services.DataService.AddPending(userId, amount)
		end
		pendingCredits = {}
	end)

	Players.PlayerRemoving:Connect(function(player)
		dirty[player] = nil
	end)
end

return EconomyService
