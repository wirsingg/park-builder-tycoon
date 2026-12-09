--[[
	Park Builder Tycoon - zentrale Einstellungen
	Alle Preise, Zeiten und Grenzen sind Balancing-Vorschläge und können hier angepasst werden.
]]

local Config = {}

-- Raster
Config.CELL = 4 -- Studs pro Baufeld
Config.GRID = 40 -- 40 x 40 Baufelder pro Grundstück
Config.PLOT_COUNT = 6 -- Grundstücke pro Server
Config.PLOT_GAP = 24 -- Abstand zwischen Grundstücken (Studs)
Config.PLAZA_DEPTH = 110 -- Tiefe des zentralen Platzes (Studs)

-- Eingang (feste Felder am Rand zum Platz hin, lokale Rasterkoordinaten)
Config.ENTRANCE = { x = 18, z = 38, w = 4, d = 2 }
-- Felder, auf denen Gäste den Park betreten (direkt hinter dem Eingangsportal)
Config.ENTRY_CELLS = { { 19, 37 }, { 20, 37 } }
-- Startwege, die jeder neue Park geschenkt bekommt
Config.STARTER_PATHS = {
	{ 19, 37 }, { 20, 37 },
	{ 19, 36 }, { 20, 36 },
	{ 19, 35 }, { 20, 35 },
	{ 19, 34 }, { 20, 34 },
}

-- Wirtschaft
Config.START_COINS = 5000
Config.SELL_REFUND = 0.5 -- Anteil der Kosten beim Abreißen
Config.TICKET_MAX_FACTOR = 3 -- Besitzer darf Ticketpreis bis zum 3-fachen Standardpreis setzen
Config.OFFLINE_RATE = 0.5 -- Offline-Einkommen = 50 % der geschätzten Online-Rate
Config.OFFLINE_CAP_HOURS = 8
Config.OFFLINE_CAP_HOURS_VAULT = 24 -- mit Gamepass "Offline-Tresor"
Config.OFFLINE_MIN_SECONDS = 60

-- NPC-Gäste
Config.MAX_GUESTS_PER_PARK = 16
Config.GUEST_WALKSPEED = 9
Config.GUEST_SPAWN_MIN = 3
Config.GUEST_SPAWN_MAX = 7
Config.HAPPY_THRESHOLD = 60 -- ab dieser Zufriedenheit gibt ein Gast beim Gehen +1 Ruf

-- Fahrgeschäfte
Config.BOARDING_TIME = 6 -- Sekunden Einstiegsphase vor jeder Fahrt

-- Speichern
Config.DATASTORE_NAME = "ParkBuilderTycoon_v1"
Config.PENDING_STORE_NAME = "ParkBuilderTycoon_Pending_v1"
Config.RATING_STORE_NAME = "ParkBuilderTycoon_Ratings_v1"
Config.AUTOSAVE_SECONDS = 60
Config.PENDING_FLUSH_SECONDS = 30

--[[
	Robux-Produkte
	Trage hier die IDs deiner Developer Products / Gamepasses ein (Creator Dashboard).
	Solange eine ID 0 ist, wird der Kauf in Roblox Studio zum Testen KOSTENLOS ausgeführt
	und im veröffentlichten Spiel als "noch nicht verfügbar" angezeigt.
]]
Config.Products = {
	InfernoDrop = 0, -- Developer Product, 399 Robux: Baurecht Inferno Drop inkl. erster Platzierung
	SpecialCoins10 = 0, -- Developer Product: 10 Special Coins
	SpecialCoins30 = 0, -- Developer Product: 30 Special Coins
	SpecialCoins80 = 0, -- Developer Product: 80 Special Coins
}
Config.GamePasses = {
	OfflineVault = 0, -- Gamepass, z. B. 149 Robux: Offline-Einkommen bis 24 Std. statt 8 Std.
}

-- Special Coins (Premium-Währung zum Sofort-Fertigstellen)
Config.START_SPECIAL_COINS = 10
Config.SMILEYS_PER_REWARD = 100 -- 100 zufriedene Gäste = +0,5 Special Coins
Config.SMILEY_REWARD = 0.5
Config.SMILEYS_PER_PENALTY = 100 -- 100 unzufriedene Gäste = -1 Special Coin
Config.SMILEY_PENALTY = 1
Config.UNHAPPY_THRESHOLD = 40 -- darunter gibt ein Gast beim Gehen einen 😞

-- Pakete im Aufladen-Shop (Robux-Preise im Creator Dashboard gleich einstellen)
Config.SpecialCoinPacks = {
	{ product = "SpecialCoins10", amount = 10, robux = 49 },
	{ product = "SpecialCoins30", amount = 30, robux = 129 },
	{ product = "SpecialCoins80", amount = 80, robux = 299 },
}

-- Kosten der Sofort-Fertigstellung in Special Coins (nach Restzeit)
Config.InstantFinishTiers = {
	{ maxSeconds = 300, special = 1 },
	{ maxSeconds = 1800, special = 3 },
	{ maxSeconds = 7200, special = 6 },
	{ maxSeconds = math.huge, special = 12 },
}

function Config.GetInstantFinishTier(remainingSeconds)
	for _, tier in ipairs(Config.InstantFinishTiers) do
		if remainingSeconds <= tier.maxSeconds then
			return tier
		end
	end
	return Config.InstantFinishTiers[#Config.InstantFinishTiers]
end

return Config
