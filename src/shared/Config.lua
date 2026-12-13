--[[
	Park Builder Tycoon - zentrale Einstellungen
	Alle Preise, Zeiten und Grenzen sind Balancing-Vorschläge und können hier angepasst werden.
]]

local Config = {}

-- Raster
Config.CELL = 4 -- Studs pro Baufeld
Config.GRID = 40 -- 40 x 40 Baufelder pro Grundstück

-- Welt & Grundstücke
-- Lage und Formen der Grundstücke stehen in WorldLayout.lua (erzeugt von tools/world/build_layout.py):
-- 12 Grundstücke pro Server (8x Standard, 2x Groß, 2x Riesig). Empfohlen: max. 8 Spieler pro Server.
-- Preise der Grundstücksgrößen. Einmal gekauft gilt die Größe für immer (auch alle kleineren).
Config.PlotTiers = {
	S = { coins = 0, robux = 0, product = nil, icon = "🟩" }, -- Standard 40x40, gratis
	L = { coins = 25000, robux = 349, product = "PlotLarge", icon = "🟨" }, -- Groß (L-Form), ~1,7x Fläche
	XL = { coins = 75000, robux = 899, product = "PlotHuge", icon = "🟥" }, -- Riesig, ~3,3x Fläche
}
Config.RELOCATE_COOLDOWN = 20 -- Sekunden zwischen zwei Umzügen
Config.MAX_SAVED_PARKS = 3 -- so viele alte Parks kann man wegspeichern (Umzug ohne Mitnehmen)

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
Config.TICKET_MAX_FACTOR = 3 -- Besitzer darf Preise bis zum 3-fachen Standardpreis setzen (mind. 5)
-- Einnahmen (Tickets + Essen) bringen Park-Level: am Anfang schnell, später langsamer
Config.LEVEL_COINS_BASE = 80 -- Level 0 -> 1 braucht 80 Coins
Config.LEVEL_COINS_STEP = 6 -- jedes weitere Level +6 Coins (Level 20: 200, Level 60: 440)
function Config.CoinsForNextLevel(level)
	return Config.LEVEL_COINS_BASE + level * Config.LEVEL_COINS_STEP
end
Config.PRICE_TOO_HIGH = 1.5 -- ab 1,5-fachem Standardpreis lassen manche Gäste es aus
Config.TOILET_SECONDS = 3 -- so lange ist man in der Toilette verschwunden

-- Müll & Wohlfühl
Config.BIN_REACH_CELLS = 3 -- Mülleimer in so vielen Feldern Abstand werden benutzt
Config.LITTER_MAX = 60 -- höchstens so viel Müll pro Park
Config.LITTER_WELLBEING = 3 -- jedes Stück Müll: -3 Wohlfühl
Config.LITTER_PICK_REWARD = 2 -- Coins fürs Aufheben
Config.LITTER_ANNOY_RADIUS = 8 -- Studs: Müll in dieser Nähe stört Gäste
-- Hausmeister: laufen herum, heben Müll auf und werfen ihn in den nächsten Mülleimer
Config.JANITORS_PER_HUT = 3 -- so viele Hausmeister passen in ein Häuschen
Config.JANITOR_HIRE_COST = { 2000, 4000 } -- Coins für den 2. und 3. Hausmeister im Häuschen
Config.JANITOR_PATH_CELLS = 120 -- je so viele Wegfelder braucht der Park einen weiteren Hausmeister
Config.JANITOR_WALKSPEED = 10
Config.JANITOR_CARRY = 3 -- so viele Stücke trägt er, bevor er zum Mülleimer geht

-- Wohlfühl: Grundwert + Deko (bis +45) − Müll − Fehlendes
Config.WELLBEING_BASE = 55
Config.WELLBEING_DECO_MAX = 45
Config.WELLBEING_MISSING_JANITOR = 10
Config.DECO_TARGET_BASE = 10 -- so viele Deko-Punkte braucht ein kleiner Park für volle Punktzahl
Config.DECO_TARGET_PER_ATTRACTION = 4
Config.DECO_TARGET_PER_PATH = 0.12
-- Deko-Punkte je Bauteil
Config.DecoPoints = {
	FlowerBed = 2, Hedge = 1, Bench = 1, Lamp = 1, Bin = 0.5,
	TreeOak = 2, TreePine = 2, TreePalm = 2.5, TreeCherry = 3, TreeGiant = 6,
	Fountain = 8, PondSmall = 4, PondLarge = 10, Water = 0.3,
	JanitorHut = 1,
}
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
Config.BOARDING_TIME = 2 -- Sekunden Einstiegsphase: jede Fahrt startet spätestens 2 Sek. nach dem Einsteigen
Config.SLIDE_SOLO_DELAY = 1.5 -- Riesenrutsche: allein geht es nach 1,5 Sek. los
Config.SLIDE_PARTY_SECONDS = 10 -- Rutsch-Gruppe wartet höchstens so lange auf Mitrutscher
Config.CONTINUOUS_RIDE_SECONDS = 60 -- Autoscooter: so lange fährt man pro Ticket, Einsteigen jederzeit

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
	ChainTower = 0, -- Developer Product, 449 Robux: Baurecht Himmels-Kettenkarussell inkl. erster Platzierung
	KartTrack = 0, -- Developer Product, 499 Robux: Baurecht Große Kartbahn inkl. erster Platzierung
	KartEngineMax = 0, -- Developer Product, 149 Robux: Kart-Motor Stufe 4 (200 ccm) sofort
	SpecialCoins10 = 0, -- Developer Product: 10 Special Coins
	SpecialCoins30 = 0, -- Developer Product: 30 Special Coins
	SpecialCoins80 = 0, -- Developer Product: 80 Special Coins
	Coins500 = 0, -- Developer Product: 500 Park-Coins (99 R$)
	Coins2500 = 0, -- Developer Product: 2.500 Park-Coins (449 R$)
	Coins8000 = 0, -- Developer Product: 8.000 Park-Coins (1.299 R$)
	Coins20000 = 0, -- Developer Product: 20.000 Park-Coins (2.899 R$)
	Coins50000 = 0, -- Developer Product: 50.000 Park-Coins (6.499 R$)
	Boost2x = 0, -- Developer Product: 30 Min. doppelte Einnahmen
	UnlockSmall = 0, -- Developer Product: ein Item bis Park-Level 30 sofort freischalten
	UnlockBig = 0, -- Developer Product: ein Item ab Park-Level 31 sofort freischalten
	PlotLarge = 0, -- Developer Product, 349 Robux: Grundstücksgröße "Groß" für immer
	PlotHuge = 0, -- Developer Product, 899 Robux: Grundstücksgröße "Riesig" für immer
	MascotBruno = 0, -- Developer Product, 99 Robux: Maskottchen Bruno sofort freischalten
	MascotCloudy = 0, -- Developer Product, 149 Robux: Maskottchen Cloudy sofort freischalten
}
-- Namen der Developer Products im Creator Dashboard. Heißt ein Produkt dort genau so
-- (Groß/Klein, Leerzeichen, Punkte und Bindestriche egal), findet der Server die ID beim Start
-- automatisch – oben muss dann nichts eingetragen werden.
Config.ProductNames = {
	InfernoDrop = "Inferno Drop",
	ChainTower = "Himmels-Kettenkarussell",
	KartTrack = "Große Kartbahn",
	KartEngineMax = "Kart-Motor 200 ccm",
	SpecialCoins10 = "10 Special Coins",
	SpecialCoins30 = "30 Special Coins",
	SpecialCoins80 = "80 Special Coins",
	Coins500 = "500 Park-Coins",
	Coins2500 = "2.500 Park-Coins",
	Coins8000 = "8.000 Park-Coins",
	Coins20000 = "20.000 Park-Coins",
	Coins50000 = "50.000 Park-Coins",
	Boost2x = "2x Boost 30 Min",
	UnlockSmall = "Freischalten klein",
	UnlockBig = "Freischalten groß",
	PlotLarge = "Grundstück Groß",
	PlotHuge = "Grundstück Riesig",
	MascotBruno = "Maskottchen Bruno",
	MascotCloudy = "Maskottchen Cloudy",
}

Config.GamePasses = {
	OfflineVault = 0, -- Gamepass, z. B. 149 Robux: Offline-Einkommen bis 24 Std. statt 8 Std.
	DoubleCoins = 0, -- Gamepass, z. B. 299 Robux: für immer doppelte Park-Coins-Einnahmen
	FastBuild = 0, -- Gamepass, z. B. 199 Robux: alle Bauzeiten halbiert
	VIP = 0, -- Gamepass, z. B. 249 Robux: +25 % Einnahmen, +1 Special Coin pro Tag, VIP-Schild
}

-- Robux-Preise nur zur Anzeige im Shop. Der echte Preis steht im Creator Dashboard und muss gleich sein!
Config.GamePassInfo = {
	{ key = "DoubleCoins", icon = "💰", robux = 299 },
	{ key = "FastBuild", icon = "⚡", robux = 199 },
	{ key = "VIP", icon = "👑", robux = 249 },
	{ key = "OfflineVault", icon = "🌙", robux = 149 },
}

-- Park-Coins-Pakete für Robux
-- Größere Pakete geben mehr Coins pro Robux (bonus = Prozent mehr als beim kleinsten Paket).
-- Richtwert Echtgeld (Robux-Kauf ca. 1,1-1,25 Cent pro Robux): 99 R$ ~ 1 EUR, 449 ~ 5 EUR,
-- 1.299 ~ 15 EUR, 2.899 ~ 35 EUR, 6.499 ~ 79 EUR.
Config.CoinPacks = {
	{ product = "Coins500", amount = 500, robux = 99, icon = "🪙", bonus = 0 },
	{ product = "Coins2500", amount = 2500, robux = 449, icon = "🪙🪙", bonus = 10 },
	{ product = "Coins8000", amount = 8000, robux = 1299, icon = "💰", bonus = 22 },
	{ product = "Coins20000", amount = 20000, robux = 2899, icon = "💰💰", bonus = 36, popular = true },
	{ product = "Coins50000", amount = 50000, robux = 6499, icon = "🏦", bonus = 52, best = true },
}

-- Einnahmen-Boost (stapelbar: jeder Kauf verlängert um 30 Min.)
Config.BOOST_PRODUCT = { product = "Boost2x", minutes = 30, multiplier = 2, robux = 59 }

-- Park-Level-Sperre überspringen (für ein bestimmtes Item)
Config.UnlockProducts = {
	{ product = "UnlockSmall", maxLevel = 30, robux = 49 },
	{ product = "UnlockBig", maxLevel = math.huge, robux = 149 },
}
Config.UNLOCK_FALLBACK_LEVEL = 15 -- falls ein Kauf ohne gemerktes Item ankommt: +15 Park-Level

Config.VIP_INCOME_BONUS = 0.25
Config.VIP_DAILY_SPECIAL = 1
Config.FASTBUILD_FACTOR = 0.5

function Config.UnlockProductFor(level)
	for _, u in ipairs(Config.UnlockProducts) do
		if level <= u.maxLevel then
			return u
		end
	end
	return Config.UnlockProducts[#Config.UnlockProducts]
end

-- kleinstes Coin-Paket, das einen Fehlbetrag deckt (sonst das größte)
function Config.CoinPackFor(missing)
	for i, pack in ipairs(Config.CoinPacks) do
		if pack.amount >= missing then
			return i, pack
		end
	end
	return #Config.CoinPacks, Config.CoinPacks[#Config.CoinPacks]
end

-- Park-Maskottchen: eines davon läuft im eigenen Park herum.
-- Freischalten über Park-Level + Coins ODER direkt mit Robux (product).
Config.Mascots = {
	{ id = "MascotSunny", level = 2, coins = 0 },
	{ id = "MascotBruno", level = 8, coins = 5000, product = "MascotBruno", robux = 99 },
	{ id = "MascotCloudy", level = 15, coins = 25000, product = "MascotCloudy", robux = 149 },
}
function Config.MascotInfo(id)
	for _, m in ipairs(Config.Mascots) do
		if m.id == id then
			return m
		end
	end
	return nil
end
Config.MASCOT_CHEER_RADIUS = 14 -- Studs: Gäste in der Nähe werden fröhlicher
Config.MASCOT_CHEER_AMOUNT = 4
Config.QUIZ_COOLDOWN = 30 -- Sekunden zwischen zwei Quizfragen pro Spieler
Config.QUIZ_WRONG_COOLDOWN = 10 -- nach einer falschen Antwort darf man schneller nochmal
Config.QUIZ_COINS_MIN = 10
Config.QUIZ_COINS_MAX = 25

-- Kartbahn: Tuning (gilt für den Spieler auf jeder Kartbahn). Maßvolle Stufen, Unterschied max. ~40 %.
Config.Kart = {
	RACE_LAPS = 3,
	PRACTICE_SECONDS = 180, -- Trainingsfahrt allein
	LOBBY_SECONDS = 20, -- Rennen wartet so lange auf Mitfahrer (🚀 Los! ab 2 Fahrern)
	COUNTDOWN = 3,
	RACE_TIMEOUT = 45, -- nach dem Sieger haben die anderen noch so lange Zeit
	REWARDS = { 60, 40, 25, 15, 10, 10 }, -- Coins nach Platz (nur Rennen mit mind. 2 Fahrern)
	Engines = {
		{ id = "E1", ccm = 50, ps = 6, top = 30, accel = 16, cost = 0 },
		{ id = "E2", ccm = 100, ps = 9, top = 34, accel = 19, cost = 2500 },
		{ id = "E3", ccm = 150, ps = 12, top = 38, accel = 22, cost = 7500 },
		{ id = "E4", ccm = 200, ps = 15, top = 42, accel = 25, cost = 20000, product = "KartEngineMax", robux = 149 },
	},
	Tires = {
		{ id = "T1", icon = "⚫", grip = 1.0, cost = 0, color = Color3.fromRGB(35, 35, 40) },
		{ id = "T2", icon = "🟠", grip = 1.12, cost = 2000, color = Color3.fromRGB(60, 50, 45) },
		{ id = "T3", icon = "🔴", grip = 1.25, cost = 6000, color = Color3.fromRGB(25, 25, 25) },
	},
	Skins = {
		{ id = "Red", color = Color3.fromRGB(239, 71, 76), rim = Color3.fromRGB(250, 250, 250), cost = 0 },
		{ id = "Blue", color = Color3.fromRGB(66, 150, 245), rim = Color3.fromRGB(250, 250, 250), cost = 0 },
		{ id = "Lime", color = Color3.fromRGB(150, 220, 90), rim = Color3.fromRGB(60, 60, 70), cost = 800 },
		{ id = "Orange", color = Color3.fromRGB(255, 150, 60), rim = Color3.fromRGB(60, 60, 70), cost = 800 },
		{ id = "Purple", color = Color3.fromRGB(160, 100, 230), rim = Color3.fromRGB(255, 214, 72), cost = 1500 },
		{ id = "Pink", color = Color3.fromRGB(255, 130, 190), rim = Color3.fromRGB(250, 250, 250), cost = 1500 },
		{ id = "Black", color = Color3.fromRGB(35, 35, 40), rim = Color3.fromRGB(255, 90, 20), cost = 3000 },
		{ id = "Gold", color = Color3.fromRGB(255, 200, 40), rim = Color3.fromRGB(35, 35, 40), cost = 8000 },
	},
}
function Config.KartPart(list, id)
	for i, item in ipairs(list) do
		if item.id == id then
			return item, i
		end
	end
	return list[1], 1
end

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
	{ maxSeconds = 14400, special = 12 },
	{ maxSeconds = math.huge, special = 20 },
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
