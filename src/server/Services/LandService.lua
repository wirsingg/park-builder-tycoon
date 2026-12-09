--[[
	Grundstücke aussuchen, kaufen und umziehen.

	- Neue Spieler starten am Platz und suchen sich ein Grundstück aus (Karte, Erkundungstour, zu Fuß).
	- Wiederkehrende Spieler bekommen automatisch ein freies Grundstück ihrer Größe
	  (bevorzugt dasselbe wie beim letzten Mal).
	- Größere Grundstücke (Groß, Riesig) kauft man einmal mit Park-Coins oder Robux;
	  danach darf man jedes freie Grundstück dieser oder einer kleineren Größe nehmen.
	- Umzug: Der ganze Park zieht mit (PlotService.LoadPark rechnet die Bauteile um).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local PlotShapes = require(Shared.PlotShapes)
local Localization = require(Shared.Localization)

local LandService = {}

local Services
local pendingClaim = {} -- [player] = plotIndex, der nach einem Robux-Kauf bezogen wird
local lastMove = {} -- [player] = os.clock() des letzten Umzugs

local function tierName(tier, data)
	return Localization.Get("tier_" .. tier, data and data.lang or "de")
end

local function rank(tier)
	return PlotShapes.Rank(tier)
end

-- Freies Grundstück für einen wiederkehrenden Spieler suchen (räumt notfalls eine Besuchskopie)
function LandService.FindPlotFor(player, data)
	local PlotService = Services.PlotService
	local existing = PlotService.GetPlotOfOwner(player.UserId)
	if existing and existing.isCopy then
		PlotService.ClearPlot(existing)
	end
	local tier = PlotShapes.Normalize(data.plotTier)
	local last = PlotService.Plots[data.lastPlot or 0]
	if last and last.ownerUserId == 0 and last.tier == tier then
		return last
	end
	local plot = PlotService.FreePlot(tier)
	if plot then
		return plot
	end
	-- Besuchskopie derselben Größe räumen
	for _, candidate in ipairs(PlotService.Plots) do
		if candidate.isCopy and candidate.tier == tier then
			PlotService.ClearPlot(candidate)
			return candidate
		end
	end
	-- Größeres Grundstück (Park passt komplett; bebaubar bleibt nur die eigene Größe)
	for r = rank(tier) + 1, #PlotShapes.Order do
		plot = PlotService.FreePlot(PlotShapes.Order[r])
		if plot then
			return plot
		end
	end
	-- Kleineres Grundstück (was nicht passt, kommt ins Lager und kehrt später zurück)
	for r = rank(tier) - 1, 1, -1 do
		plot = PlotService.FreePlot(PlotShapes.Order[r])
		if plot then
			return plot
		end
	end
	for _, candidate in ipairs(PlotService.Plots) do
		if candidate.isCopy then
			PlotService.ClearPlot(candidate)
			return candidate
		end
	end
	return nil
end

-- Park des Spielers auf das Grundstück laden. Liefert eingelagerte/zurückgeholte Anzahl.
function LandService.Place(player, data, plot)
	local stored, restored = Services.PlotService.LoadPark(plot, player.UserId, player.DisplayName, data, player, false)
	data.plotTier = plot.tier
	data.lastPlot = plot.index
	return stored, restored
end

local function reportMove(player, stored, restored)
	if stored > 0 then
		Services.EconomyService.Notify(player, "msg_stash_stored", stored)
	end
	if restored > 0 then
		Services.EconomyService.Notify(player, "msg_stash_restored", restored)
	end
end
LandService.ReportMove = reportMove

-- Ganzen Park auf ein anderes (freies) Grundstück umziehen
function LandService.MoveTo(player, plot)
	local data = Services.DataService.Get(player)
	if not data or plot.ownerUserId ~= 0 then
		return false
	end
	local PlotService = Services.PlotService
	local old = PlotService.GetPlotOfPlayer(player)
	local firstPlot = old == nil
	if old then
		PlotService.ClearPlot(old)
	end
	lastMove[player] = os.clock()
	local stored, restored = LandService.Place(player, data, plot)
	PlotService.TeleportToPlot(player, plot)
	Services.EconomyService.MarkDirty(player)
	Services.DataService.PublishRating(player.UserId, plot.rating)
	task.spawn(Services.DataService.Save, player, false)
	if firstPlot then
		Services.EconomyService.Notify(player, "msg_plot_claimed", tierName(plot.tier, data))
		if not data.tutorialDone then
			data.tutorialDone = true
			task.delay(2.5, function()
				if player.Parent then
					Services.EconomyService.Notify(player, "welcome")
				end
			end)
		end
	else
		Services.EconomyService.Notify(player, "msg_plot_moved", tierName(plot.tier, data))
	end
	reportMove(player, stored, restored)
	return true
end

-- Grundstück nehmen (index 0 = nächstes passendes freies Grundstück)
function LandService.Claim(player, index)
	local data = Services.DataService.Get(player)
	if not data or type(index) ~= "number" then
		return { ok = false, message = "msg_blocked" }
	end
	local PlotService = Services.PlotService
	local plot
	if index == 0 then
		for r = rank(data.maxTier), 1, -1 do
			plot = PlotService.FreePlot(PlotShapes.Order[r])
			if plot then
				break
			end
		end
		if not plot then
			return { ok = false, message = "msg_no_free_plot" }
		end
	else
		plot = PlotService.Plots[math.floor(index)]
	end
	if not plot then
		return { ok = false, message = "msg_blocked" }
	end
	if plot.ownerUserId == player.UserId and not plot.isCopy then
		return { ok = false, message = "msg_plot_yours" }
	end
	if plot.ownerUserId ~= 0 then
		return { ok = false, message = "msg_plot_taken" }
	end
	if lastMove[player] and os.clock() - lastMove[player] < Config.RELOCATE_COOLDOWN then
		return { ok = false, message = "msg_move_wait" }
	end
	if rank(plot.tier) > rank(data.maxTier) then
		return { ok = false, needBuy = plot.tier }
	end
	local ok = LandService.MoveTo(player, plot)
	return { ok = ok }
end

-- Größe freischalten (nach Coins- oder Robux-Kauf)
function LandService.GrantTier(player, tier)
	local data = Services.DataService.Get(player)
	if not data or not Config.PlotTiers[tier] then
		return
	end
	if rank(tier) > rank(data.maxTier) then
		data.maxTier = tier
	end
	Services.EconomyService.MarkDirty(player)
	Services.EconomyService.Notify(player, "msg_tier_bought", tierName(tier, data))
	-- Steht der Spieler schon auf einem größeren Grundstück, wird die neue Fläche sofort bebaubar
	local plot = Services.PlotService.GetPlotOfPlayer(player)
	if plot and plot.shape.restricted then
		task.defer(function()
			if Services.PlotService.GetPlotOfPlayer(player) == plot then
				Services.PlotService.ClearPlot(plot)
				local stored, restored = LandService.Place(player, data, plot)
				reportMove(player, stored, restored)
			end
		end)
	end
	local index = pendingClaim[player]
	pendingClaim[player] = nil
	if index then
		task.defer(function()
			local target = Services.PlotService.Plots[index]
			if target and target.ownerUserId == 0 and player.Parent then
				lastMove[player] = nil
				LandService.MoveTo(player, target)
			end
		end)
	end
end

function LandService.BuyTier(player, tier, method, index)
	local data = Services.DataService.Get(player)
	local info = Config.PlotTiers[tier]
	if not data or not info or not info.product then
		return { ok = false, message = "msg_blocked" }
	end
	if type(index) ~= "number" then
		index = nil
	end
	if rank(data.maxTier) >= rank(tier) then
		if index then
			return LandService.Claim(player, index)
		end
		return { ok = true }
	end
	if method == "coins" then
		if not Services.EconomyService.TrySpend(player, info.coins) then
			return { ok = false, message = "msg_not_enough_coins" }
		end
		pendingClaim[player] = index
		LandService.GrantTier(player, tier)
		return { ok = true }
	elseif method == "robux" then
		pendingClaim[player] = index
		return { ok = Services.MonetizationService.PromptPlotTier(player, tier) }
	end
	return { ok = false, message = "msg_blocked" }
end

function LandService.Init(services)
	Services = services
end

function LandService.Start()
	Remotes.Get("ClaimPlot").OnServerInvoke = function(player, index)
		return LandService.Claim(player, index)
	end
	Remotes.Get("BuyPlotTier").OnServerInvoke = function(player, tier, method, index)
		if type(tier) ~= "string" or type(method) ~= "string" then
			return { ok = false }
		end
		return LandService.BuyTier(player, tier, method, index)
	end
	Players.PlayerRemoving:Connect(function(player)
		pendingClaim[player] = nil
		lastMove[player] = nil
	end)
end

return LandService
