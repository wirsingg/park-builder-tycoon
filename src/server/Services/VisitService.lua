--[[
	Andere Parks besuchen:
	- Park ist auf diesem Server: direkt hinlaufen/teleportieren
	- Besitzer ist auf einem anderen Server dieses Spiels: zu ihm teleportieren
	- Besitzer offline: Besuchsserver (Reserved Server) mit einer Kopie seines Parks
	  Ticket-Coins von Besuchern werden dem Besitzer trotzdem gutgeschrieben.
	- Favoriten und "Zufälliger Park" (aus der Bestenliste)
]]

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local VisitService = {}

local Services
local nameCache = {}

local function nameOf(userId)
	if nameCache[userId] then
		return nameCache[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.DisplayName
		return player.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and name then
		nameCache[userId] = name
		return name
	end
	return "Park " .. tostring(userId)
end
VisitService.NameOf = nameOf

local function teleportFailed(player, reason)
	Services.EconomyService.Notify(player, "msg_visit_failed", tostring(reason))
end

function VisitService.Visit(player, userId)
	if type(userId) ~= "number" then
		return false
	end
	if userId == player.UserId then
		VisitService.GoHome(player)
		return true
	end
	-- 1) Park ist auf diesem Server
	local plot = Services.PlotService.GetPlotOfOwner(userId)
	if plot then
		Services.PlotService.TeleportToPlot(player, plot)
		return true
	end
	-- 2) Besitzer ist auf einem anderen Server
	local ok, sameGame, _, placeId, jobId = pcall(function()
		return TeleportService:GetPlayerPlaceInstanceAsync(userId)
	end)
	if ok and sameGame and placeId == game.PlaceId and jobId and jobId ~= game.JobId then
		local tpOk, err = pcall(function()
			local options = Instance.new("TeleportOptions")
			options.ServerInstanceId = jobId
			TeleportService:TeleportAsync(game.PlaceId, { player }, options)
		end)
		if not tpOk then
			teleportFailed(player, err)
		end
		return tpOk
	end
	-- 3) Besuchsserver mit Kopie
	local tpOk, err = pcall(function()
		local code = TeleportService:ReserveServer(game.PlaceId)
		local options = Instance.new("TeleportOptions")
		options.ReservedServerAccessCode = code
		options:SetTeleportData({ visitUserId = userId })
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not tpOk then
		teleportFailed(player, err)
	end
	return tpOk
end

function VisitService.VisitRandom(player)
	local candidates = {}
	for _, plot in ipairs(Services.PlotService.Plots) do
		if plot.ownerUserId ~= 0 and plot.ownerUserId ~= player.UserId then
			table.insert(candidates, plot.ownerUserId)
		end
	end
	for _, userId in ipairs(Services.DataService.TopParks(50)) do
		if userId ~= player.UserId then
			table.insert(candidates, userId)
		end
	end
	if #candidates == 0 then
		Services.EconomyService.Notify(player, "msg_no_parks")
		return false
	end
	return VisitService.Visit(player, candidates[math.random(1, #candidates)])
end

function VisitService.GoHome(player)
	local plot = Services.PlotService.GetPlotOfPlayer(player)
	if plot then
		Services.PlotService.TeleportToPlot(player, plot)
		return true
	end
	return false
end

function VisitService.ToggleFavorite(player, userId)
	local data = Services.DataService.Get(player)
	if not data or type(userId) ~= "number" or userId == player.UserId then
		return false
	end
	for i, id in ipairs(data.favorites) do
		if id == userId then
			table.remove(data.favorites, i)
			Services.EconomyService.MarkDirty(player)
			Services.EconomyService.Notify(player, "msg_fav_removed")
			return false
		end
	end
	if #data.favorites >= 50 then
		table.remove(data.favorites, 1)
	end
	table.insert(data.favorites, userId)
	Services.EconomyService.MarkDirty(player)
	Services.EconomyService.Notify(player, "msg_fav_added")
	return true
end

function VisitService.GetFavorites(player)
	local data = Services.DataService.Get(player)
	if not data then
		return {}
	end
	local list = {}
	for _, userId in ipairs(data.favorites) do
		table.insert(list, { userId = userId, name = nameOf(userId) })
	end
	return list
end

-- Spieler kommt über einen Besuchs-Teleport an: Kopie des Ziel-Parks laden
function VisitService.HandleArrival(player)
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	if not ok or type(joinData) ~= "table" then
		return
	end
	local teleportData = joinData.TeleportData
	if type(teleportData) ~= "table" or type(teleportData.visitUserId) ~= "number" then
		return
	end
	local userId = teleportData.visitUserId
	local plot = Services.PlotService.GetPlotOfOwner(userId)
	if not plot then
		local data = Services.DataService.ReadOnly(userId)
		-- Grundstück derselben Größe bevorzugen, damit die Kopie genauso aussieht
		local free = data and Services.PlotService.FreePlot(data.plotTier ~= "" and data.plotTier or "S")
			or Services.PlotService.FreePlot()
		if data and free then
			Services.PlotService.LoadPark(free, userId, nameOf(userId), data, nil, true)
			plot = free
		end
	end
	if plot then
		task.wait(1)
		Services.PlotService.TeleportToPlot(player, plot)
	else
		Services.EconomyService.Notify(player, "msg_no_parks")
	end
end

function VisitService.Init(services)
	Services = services
end

function VisitService.Start()
	Remotes.Get("Visit").OnServerInvoke = function(player, userId)
		return VisitService.Visit(player, userId)
	end
	Remotes.Get("VisitRandom").OnServerInvoke = function(player)
		return VisitService.VisitRandom(player)
	end
	Remotes.Get("GoHome").OnServerInvoke = function(player)
		return VisitService.GoHome(player)
	end
	Remotes.Get("ToggleFavorite").OnServerInvoke = function(player, userId)
		return VisitService.ToggleFavorite(player, userId)
	end
	Remotes.Get("GetFavorites").OnServerInvoke = function(player)
		return VisitService.GetFavorites(player)
	end
end

return VisitService
