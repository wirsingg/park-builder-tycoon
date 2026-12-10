--[[
	Park Builder Tycoon - Server-Einstieg
	Startet alle Services und kümmert sich um Betreten/Verlassen von Spielern.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

Remotes.Init()

require(Shared.Audio).InitGroups()

-- Detaillierte 3D-Modelle laden (falls in AssetIds eingetragen), bevor die Welt gebaut wird
local okMeshes, meshErr = pcall(function()
	require(Shared.MeshLibrary).LoadAll(20)
end)
if not okMeshes then
	warn("[Park Builder Tycoon] Modelle konnten nicht geladen werden:", meshErr)
end

local ServicesFolder = script.Parent:WaitForChild("Services")
local Services = {
	DataService = require(ServicesFolder.DataService),
	WorldService = require(ServicesFolder.WorldService),
	LandService = require(ServicesFolder.LandService),
	PlotService = require(ServicesFolder.PlotService),
	EconomyService = require(ServicesFolder.EconomyService),
	MonetizationService = require(ServicesFolder.MonetizationService),
	BuildService = require(ServicesFolder.BuildService),
	RideService = require(ServicesFolder.RideService),
	StallService = require(ServicesFolder.StallService),
	GuestService = require(ServicesFolder.GuestService),
	VisitService = require(ServicesFolder.VisitService),
	LitterService = require(ServicesFolder.LitterService),
	BowlingService = require(ServicesFolder.BowlingService),
	MascotService = require(ServicesFolder.MascotService),
	CarService = require(ServicesFolder.CarService),
	JanitorService = require(ServicesFolder.JanitorService),
	KartService = require(ServicesFolder.KartService),
}

local ORDER = {
	"DataService", "WorldService", "PlotService", "LandService", "EconomyService", "MonetizationService",
	"BuildService", "RideService", "StallService", "GuestService", "VisitService", "LitterService", "BowlingService", "MascotService", "JanitorService", "KartService",
	"CarService",
}

for _, name in ipairs(ORDER) do
	Services[name].Init(Services)
end
for _, name in ipairs(ORDER) do
	Services[name].Start()
end

local DataService = Services.DataService
local PlotService = Services.PlotService
local EconomyService = Services.EconomyService
local VisitService = Services.VisitService

local function onPlayerAdded(player)
	local data = DataService.Load(player)
	if not data then
		player:Kick("Dein Park konnte gerade nicht geladen werden. Bitte versuche es gleich noch einmal. / Your park could not be loaded, please try again.")
		return
	end
	if not player.Parent then
		DataService.Release(player)
		return
	end

	-- Neue Spieler suchen sich ihr Grundstück selbst aus (Karte / Erkundungstour), alle anderen
	-- bekommen automatisch ein freies Grundstück ihrer Größe.
	local LandService = Services.LandService
	local plot = nil
	local report = nil
	local moved = nil
	if data.plotTier ~= "" then
		plot = LandService.FindPlotFor(player, data)
		if plot then
			local stored, restored = LandService.Place(player, data, plot)
			moved = { stored, restored }
			report = EconomyService.ApplyOffline(player, data, plot)
		else
			EconomyService.Notify(player, "msg_no_plot")
		end
	end

	local function placeCharacter()
		task.wait(0.3)
		local current = PlotService.GetPlotOfPlayer(player)
		if current then
			PlotService.TeleportToPlot(player, current)
		end
	end
	player.CharacterAdded:Connect(placeCharacter)
	if player.Character then
		task.spawn(placeCharacter)
	end

	EconomyService.MarkDirty(player)
	task.delay(2, function()
		if not player.Parent then
			return
		end
		if report and report.coins > 0 then
			Remotes.Get("OfflineReport"):FireClient(player, report)
		end
		if data.plotTier == "" then
			-- Neuer Spieler: erst ein Grundstück aussuchen (Willkommen-Tipp kommt danach)
			EconomyService.Notify(player, "land_welcome")
		elseif not data.tutorialDone then
			data.tutorialDone = true
			EconomyService.Notify(player, "welcome")
		end
		if moved then
			LandService.ReportMove(player, moved[1], moved[2])
		end
		if not DataService.Enabled then
			EconomyService.Notify(player, "msg_saved_off")
		end
	end)
	task.spawn(EconomyService.ClaimPendingFor, player)
	task.spawn(VisitService.HandleArrival, player)
	if plot then
		DataService.PublishRating(player.UserId, plot.rating)
	end
end

local function onPlayerRemoving(player)
	local plot = PlotService.GetPlotOfPlayer(player)
	if plot then
		DataService.PublishRating(player.UserId, plot.rating)
	end
	if DataService.Get(player) then
		DataService.Release(player)
	end
	if plot then
		PlotService.ClearPlot(plot)
	end
end

Remotes.Get("SetLanguage").OnServerInvoke = function(player, lang)
	local data = DataService.Get(player)
	if data and (lang == "de" or lang == "en") then
		data.lang = lang
		EconomyService.MarkDirty(player)
		return true
	end
	return false
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- Bewertungen regelmäßig veröffentlichen (für "Zufälliger Park")
task.spawn(function()
	while true do
		task.wait(300)
		for _, plot in ipairs(PlotService.Plots) do
			if plot.ownerPlayer and not plot.isCopy then
				DataService.PublishRating(plot.ownerUserId, plot.rating)
			end
		end
	end
end)

print("[Park Builder Tycoon] Server gestartet")
