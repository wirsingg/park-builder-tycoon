--[[
	Zentrale Liste aller RemoteEvents/RemoteFunctions.
	Server: Remotes.Init() legt sie an. Client: Remotes.Get(name) wartet auf sie.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.Functions = {
	"Place", -- (itemId, x, z, rot) -> ok, messageKey
	"Remove", -- (uid) -> ok, messageKey
	"SetTicket", -- (uid, price) -> ok
	"Rename", -- (kind "park"|"item", uid, text) -> ok, filteredText/messageKey
	"InstantFinish", -- (uid) -> ok
	"BuySpecial", -- (itemId) -> ok
	"BuyVault", -- () -> ok
	"BuySpecialCoins", -- (packIndex) -> ok
	"BuyCoins", -- (packIndex) -> ok
	"BuyBoost", -- () -> ok
	"BuyUnlock", -- (itemId) -> ok
	"BuyPass", -- (passKey) -> ok
	"LeaveRide", -- () -> ok  (jederzeit aussteigen)
	"SlideGo", -- () -> ok  (Rutsch-Gruppe sofort starten)
	"SaveSettings", -- ({music, rides, effects}) -> ok
	"BowlingThrow", -- (aim 0..1) -> ok
	"BowlingGo", -- () -> ok  (Gruppe sofort starten)
	"BowlingLeave", -- () -> ok
	"Visit", -- (userId) -> ok, message
	"VisitRandom", -- () -> ok, message
	"ToggleFavorite", -- (userId) -> isFavorite
	"GetFavorites", -- () -> { {userId, name} }
	"GoHome", -- ()
	"SetLanguage", -- (lang)
	"GetState", -- () -> state
	"Eat", -- (slot) -> ok
	"MascotUnlock", -- (mascotId, useRobux) -> ok
	"MascotSelect", -- (mascotId | "") -> ok
	"QuizAnswer", -- (choiceIndex) -> { correct, answer, reward }
	"HireJanitor", -- (uid des Hausmeister-Häuschens) -> ok
	"ClaimPlot", -- (plotIndex, keepPark) -> { ok, message, needBuy = tier } (Grundstück nehmen / umziehen)
	"BuyPlotTier", -- (tier, "coins"|"robux", plotIndex?, keepPark) -> { ok, message }
	"KartShop", -- (action "buy"|"equip"|"robux", partId) -> ok (Tuning-Werkstatt)
	"KartGo", -- () -> ok (Rennen sofort starten, ab 2 Fahrern)
	"SavedPark", -- ("load"|"delete", id, force?) -> { ok, message, missing, total } (gespeicherte Parks)
}

Remotes.Events = {
	"State", -- Server -> Client: Spielerzustand
	"Notify", -- Server -> Client: (key, ...)
	"OfflineReport", -- Server -> Client: Bericht
	"RideState", -- Server -> Client: (riding:boolean)
	"Inventory", -- Server -> Client: gekaufte Sachen in den Händen
	"Bowling", -- Server -> Client: Spielstand auf der Bowlingbahn
	"Kart", -- Server -> Client: Kartbahn-Status (Runde, Zeiten, Platz, Ampel) / { shop = true } / { record = t }
	"Quiz", -- Server -> Client: Maskottchen-Quiz { mascot, kind, question, choices } oder nil (schließen)
}

local FOLDER_NAME = "Remotes"

function Remotes.Init()
	assert(RunService:IsServer(), "Remotes.Init nur auf dem Server")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(Remotes.Functions) do
		if not folder:FindFirstChild(name) then
			local rf = Instance.new("RemoteFunction")
			rf.Name = name
			rf.Parent = folder
		end
	end
	for _, name in ipairs(Remotes.Events) do
		if not folder:FindFirstChild(name) then
			local re = Instance.new("RemoteEvent")
			re.Name = name
			re.Parent = folder
		end
	end
	return folder
end

function Remotes.Get(name)
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name)
end

return Remotes
