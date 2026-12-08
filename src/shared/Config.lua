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
	InstantFinishS = 0, -- Developer Product, z. B. 9 Robux: Restzeit bis 5 Min.
	InstantFinishM = 0, -- Developer Product, z. B. 25 Robux: Restzeit bis 30 Min.
	InstantFinishL = 0, -- Developer Product, z. B. 49 Robux: Restzeit bis 2 Std.
	InstantFinishXL = 0, -- Developer Product, z. B. 99 Robux: Restzeit über 2 Std.
}
Config.GamePasses = {
	OfflineVault = 0, -- Gamepass, z. B. 149 Robux: Offline-Einkommen bis 24 Std. statt 8 Std.
}

-- Preisstufen für Sofort-Fertigstellung (Preis richtet sich nach der Restzeit)
Config.InstantFinishTiers = {
	{ maxSeconds = 300, product = "InstantFinishS", robux = 9 },
	{ maxSeconds = 1800, product = "InstantFinishM", robux = 25 },
	{ maxSeconds = 7200, product = "InstantFinishL", robux = 49 },
	{ maxSeconds = math.huge, product = "InstantFinishXL", robux = 99 },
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
