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
local pendingClaim = {} -- [player] = { index, keep } – Grundstück, das nach einem Robux-Kauf bezogen wird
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

-- Gespeicherte Parks (Spieler hat beim Umzug "Nein" gesagt): Liste für die Anzeige
function LandService.SavedSummary(data)
	local list = {}
	for _, saved in ipairs(type(data.savedParks) == "table" and data.savedParks or {}) do
		table.insert(list, {
			id = saved.id,
			name = saved.name,
			tier = saved.tier,
			count = #saved.items + #(saved.stash or {}),
			savedAt = saved.savedAt,
		})
	end
	return list
end

local function savedFull(data)
	return type(data.savedParks) == "table" and #data.savedParks >= Config.MAX_SAVED_PARKS
end

-- Aktuellen Park wegspeichern und auf dem Grundstück der Größe `tier` leer neu anfangen
local function archivePark(data, tier, name)
	data.savedParks = type(data.savedParks) == "table" and data.savedParks or {}
	data.nextSavedId = (data.nextSavedId or 0) + 1
	table.insert(data.savedParks, {
		id = data.nextSavedId,
		name = name,
		tier = PlotShapes.Normalize(data.plotTier),
		items = data.items,
		stash = data.stash or {},
		savedAt = os.time(),
	})
	local items = {}
	local uid = data.nextUid or 1
	for _, cell in ipairs(PlotShapes.StarterPaths(tier)) do
		table.insert(items, { uid = uid, id = "PathPaved", x = cell[1], z = cell[2], r = 0, finishAt = 0 })
		uid = uid + 1
	end
	data.nextUid = uid
	data.items = items
	data.stash = {}
	data.plotTier = tier
end

-- Ganzen Park auf ein anderes (freies) Grundstück umziehen.
-- keep = false: Park wird gespeichert, auf dem neuen Grundstück geht es leer los.
function LandService.MoveTo(player, plot, keep)
	local data = Services.DataService.Get(player)
	if not data or plot.ownerUserId ~= 0 then
		return false
	end
	local PlotService = Services.PlotService
	local old = PlotService.GetPlotOfPlayer(player)
	local firstPlot = old == nil
	local parkName = old and PlotService.ParkName(old) or ""
	if old then
		PlotService.ClearPlot(old)
	end
	lastMove[player] = os.clock()
	local fresh = keep == false and not firstPlot
	if fresh then
		archivePark(data, plot.tier, parkName)
	end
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
	elseif fresh then
		Services.EconomyService.Notify(player, "msg_plot_fresh", tierName(plot.tier, data))
	else
		Services.EconomyService.Notify(player, "msg_plot_moved", tierName(plot.tier, data))
	end
	reportMove(player, stored, restored)
	return true
end

-- Grundstück nehmen (index 0 = nächstes passendes freies Grundstück).
-- keep: Park mitnehmen (Standard) oder wegspeichern und neu anfangen (false)
function LandService.Claim(player, index, keep)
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
	if keep == false and PlotService.GetPlotOfPlayer(player) and savedFull(data) then
		return { ok = false, message = "msg_saved_full" }
	end
	local ok = LandService.MoveTo(player, plot, keep)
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
	local pending = pendingClaim[player]
	pendingClaim[player] = nil
	if pending then
		task.defer(function()
			local target = Services.PlotService.Plots[pending.index]
			if target and target.ownerUserId == 0 and player.Parent then
				lastMove[player] = nil
				LandService.MoveTo(player, target, pending.keep)
			end
		end)
	end
end

function LandService.BuyTier(player, tier, method, index, keep)
	local data = Services.DataService.Get(player)
	local info = Config.PlotTiers[tier]
	if not data or not info or not info.product then
		return { ok = false, message = "msg_blocked" }
	end
	if type(index) ~= "number" then
		index = nil
	end
	if keep ~= false then
		keep = true
	end
	if rank(data.maxTier) >= rank(tier) then
		if index then
			return LandService.Claim(player, index, keep)
		end
		return { ok = true }
	end
	-- Erst prüfen, dann kassieren: Speicher für den alten Park muss frei sein
	if index and not keep and Services.PlotService.GetPlotOfPlayer(player) and savedFull(data) then
		return { ok = false, message = "msg_saved_full" }
	end
	local pending = index and { index = math.floor(index), keep = keep } or nil
	if method == "coins" then
		if not Services.EconomyService.TrySpend(player, info.coins) then
			return { ok = false, message = "msg_not_enough_coins" }
		end
		pendingClaim[player] = pending
		LandService.GrantTier(player, tier)
		return { ok = true }
	elseif method == "robux" then
		pendingClaim[player] = pending
		return { ok = Services.MonetizationService.PromptPlotTier(player, tier) }
	end
	return { ok = false, message = "msg_blocked" }
end

-- Gespeicherten Park auf das aktuelle Grundstück dazuladen.
-- Alles, was nicht passt, bleibt draußen; mit force = true kommt der Rest ins Lager
-- (und wird automatisch aufgestellt, sobald Platz ist).
function LandService.LoadSaved(player, id, force)
	local data = Services.DataService.Get(player)
	local PlotService = Services.PlotService
	local plot = PlotService.GetPlotOfPlayer(player)
	if not data or not plot or type(id) ~= "number" or type(data.savedParks) ~= "table" then
		return { ok = false, message = "msg_blocked" }
	end
	local pos, saved
	for i, entry in ipairs(data.savedParks) do
		if entry.id == id then
			pos, saved = i, entry
		end
	end
	if not saved then
		return { ok = false, message = "msg_blocked" }
	end
	local from = PlotShapes.Get(saved.tier)
	local core = plot.shape.core
	-- Was genauso schon dasteht (z. B. die Start-Wege am Eingang), nicht doppelt laden
	local existing = {}
	for _, item in ipairs(data.items) do
		existing[("%s:%d:%d:%d"):format(item.id, item.x - core[1], item.z - core[2], item.r or 0)] = true
	end
	-- Gespeicherte Teile wie Lager-Teile behandeln (Koordinaten relativ zum Kern, neue uids)
	local incoming = {}
	local uid = data.nextUid or 1
	local function add(item, rx, rz)
		if existing[("%s:%d:%d:%d"):format(item.id, rx, rz, item.r or 0)] then
			return
		end
		local copy = table.clone(item)
		copy.x = rx
		copy.z = rz
		copy.uid = uid
		uid = uid + 1
		table.insert(incoming, copy)
	end
	for _, item in ipairs(saved.items) do
		add(item, item.x - from.core[1], item.z - from.core[2])
	end
	for _, item in ipairs(saved.stash or {}) do
		add(item, item.x, item.z)
	end
	local current = PlotShapes.Normalize(data.plotTier)
	local kept, rest, _, restored = PlotShapes.Convert(data.items, incoming, current, plot.shape)
	local missing = #incoming - restored
	if missing > 0 and not force then
		return { ok = false, missing = missing, total = #incoming }
	end
	-- Übernehmen: Park neu aufbauen
	PlotService.ClearPlot(plot)
	data.items = kept
	for _, item in ipairs(data.stash or {}) do
		table.insert(rest, item)
	end
	data.stash = rest
	data.nextUid = uid
	data.plotTier = plot.tier
	table.remove(data.savedParks, pos)
	LandService.Place(player, data, plot)
	Services.EconomyService.MarkDirty(player)
	Services.EconomyService.Notify(player, "msg_saved_loaded", restored)
	if missing > 0 then
		Services.EconomyService.Notify(player, "msg_stash_stored", missing)
	end
	task.spawn(Services.DataService.Save, player, false)
	return { ok = true }
end

function LandService.DeleteSaved(player, id)
	local data = Services.DataService.Get(player)
	if not data or type(data.savedParks) ~= "table" then
		return { ok = false }
	end
	for i, entry in ipairs(data.savedParks) do
		if entry.id == id then
			table.remove(data.savedParks, i)
			Services.EconomyService.MarkDirty(player)
			return { ok = true }
		end
	end
	return { ok = false }
end

function LandService.Init(services)
	Services = services
end

function LandService.Start()
	Remotes.Get("ClaimPlot").OnServerInvoke = function(player, index, keep)
		return LandService.Claim(player, index, keep ~= false)
	end
	Remotes.Get("BuyPlotTier").OnServerInvoke = function(player, tier, method, index, keep)
		if type(tier) ~= "string" or type(method) ~= "string" then
			return { ok = false }
		end
		return LandService.BuyTier(player, tier, method, index, keep ~= false)
	end
	Remotes.Get("SavedPark").OnServerInvoke = function(player, action, id, force)
		if action == "load" then
			return LandService.LoadSaved(player, id, force == true)
		elseif action == "delete" then
			return LandService.DeleteSaved(player, id)
		end
		return { ok = false }
	end
	Players.PlayerRemoving:Connect(function(player)
		pendingClaim[player] = nil
		lastMove[player] = nil
	end)
end

return LandService
