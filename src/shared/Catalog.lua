--[[
	Baukatalog für das MVP.
	size = { Breite (X), Tiefe (Z) } in Baufeldern
	cost = Park-Coins, buildTime = Sekunden, rep = benötigter Park-Ruf
	Fahrgeschäfte: ticket = Standard-Ticketpreis, capacity = Sitze, duration = Fahrtdauer (Sek.)
	Stände: price = Preis pro Verkauf an Gäste
]]

local Catalog = {}

Catalog.Categories = { "path", "water", "deco", "stall", "ride" }

Catalog.Items = {
	-- Wege
	PathPaved = {
		category = "path", name = { de = "Pflasterweg", en = "Paved Path" },
		size = { 1, 1 }, cost = 5, buildTime = 2, rep = 0, icon = "🟫",
	},
	PathGravel = {
		category = "path", name = { de = "Kiesweg", en = "Gravel Path" },
		size = { 1, 1 }, cost = 3, buildTime = 2, rep = 0, icon = "⬜",
	},
	PathWood = {
		category = "path", name = { de = "Holzbohlen", en = "Boardwalk" },
		size = { 1, 1 }, cost = 8, buildTime = 3, rep = 10, icon = "🪵",
	},
	PathCobble = {
		category = "path", name = { de = "Kopfsteinpflaster", en = "Cobblestone" },
		size = { 1, 1 }, cost = 8, buildTime = 2, rep = 0, icon = "🪨",
	},
	PathBrick = {
		category = "path", name = { de = "Ziegelmuster", en = "Brick Pattern" },
		size = { 1, 1 }, cost = 8, buildTime = 2, rep = 0, icon = "🧱",
	},
	PathChecker = {
		category = "path", name = { de = "Schachbrett", en = "Checkerboard" },
		size = { 1, 1 }, cost = 10, buildTime = 2, rep = 5, icon = "🏁",
	},
	PathMarble = {
		category = "path", name = { de = "Marmor mit Rosette", en = "Marble Rosette" },
		size = { 1, 1 }, cost = 15, buildTime = 3, rep = 20, icon = "🔷",
	},
	PathRainbow = {
		category = "path", name = { de = "Regenbogenstreifen", en = "Rainbow Stripes" },
		size = { 1, 1 }, cost = 12, buildTime = 2, rep = 10, icon = "🌈",
	},
	PathStar = {
		category = "path", name = { de = "Sternfliese", en = "Star Tile" },
		size = { 1, 1 }, cost = 12, buildTime = 2, rep = 15, icon = "⭐",
	},
	PathCandy = {
		category = "path", name = { de = "Bonbon-Fliesen", en = "Candy Tiles" },
		size = { 1, 1 }, cost = 12, buildTime = 2, rep = 12, icon = "🍬",
	},

	-- Deko & Komfort
	TreeOak = {
		category = "deco", name = { de = "Eiche", en = "Oak Tree" },
		size = { 1, 1 }, cost = 60, buildTime = 4, rep = 0, icon = "🌳", tags = { green = true },
	},
	TreePine = {
		category = "deco", name = { de = "Kiefer", en = "Pine Tree" },
		size = { 1, 1 }, cost = 60, buildTime = 4, rep = 0, icon = "🌲", tags = { green = true },
	},
	TreePalm = {
		category = "deco", name = { de = "Palme", en = "Palm Tree" },
		size = { 1, 1 }, cost = 90, buildTime = 4, rep = 15, icon = "🌴", tags = { green = true },
	},
	TreeCherry = {
		category = "deco", name = { de = "Kirschblütenbaum", en = "Cherry Blossom" },
		size = { 1, 1 }, cost = 120, buildTime = 5, rep = 15, icon = "🌸", tags = { green = true },
	},
	TreeGiant = {
		category = "deco", name = { de = "Riesen-Eiche", en = "Giant Oak" },
		size = { 2, 2 }, cost = 250, buildTime = 6, rep = 20, icon = "🌳", tags = { green = true },
	},
	Hedge = {
		category = "deco", name = { de = "Hecke", en = "Hedge" },
		size = { 1, 1 }, cost = 20, buildTime = 2, rep = 0, icon = "🟩", tags = { green = true },
	},
	FlowerBed = {
		category = "deco", name = { de = "Blumenbeet", en = "Flower Bed" },
		size = { 1, 1 }, cost = 35, buildTime = 3, rep = 0, icon = "🌷", tags = { green = true },
	},
	Bench = {
		category = "deco", name = { de = "Sitzbank", en = "Bench" },
		size = { 1, 1 }, cost = 40, buildTime = 3, rep = 0, icon = "🪑", tags = { bench = true }, overPath = true,
	},
	Bin = {
		category = "deco", name = { de = "Mülleimer", en = "Trash Can" },
		size = { 1, 1 }, cost = 25, buildTime = 2, rep = 0, icon = "🗑️", tags = { bin = true }, overPath = true,
	},
	Lamp = {
		category = "deco", name = { de = "Laterne", en = "Lamp Post" },
		size = { 1, 1 }, cost = 35, buildTime = 3, rep = 5, icon = "🏮", tags = { light = true }, overPath = true, anywhere = true,
	},
	Fountain = {
		category = "deco", name = { de = "Springbrunnen", en = "Fountain" },
		size = { 2, 2 }, cost = 350, buildTime = 5, rep = 10, icon = "⛲", tags = { green = true, water = true },
	},

	-- Stände
	SnackStall = {
		category = "stall", name = { de = "Pommesbude", en = "Fries Stand" },
		size = { 2, 2 }, cost = 300, buildTime = 8, rep = 0, icon = "🍟", price = 8, need = "food",
	},
	IceCream = {
		category = "stall", name = { de = "Eisstand", en = "Ice Cream Stand" },
		size = { 2, 2 }, cost = 450, buildTime = 12, rep = 3, icon = "🍦", price = 10, need = "food",
	},
	Lemonade = {
		category = "stall", name = { de = "Limonadenstand", en = "Lemonade Stand" },
		size = { 2, 2 }, cost = 250, buildTime = 8, rep = 0, icon = "🍋", price = 6, need = "drink",
	},
	Burger = {
		category = "stall", name = { de = "Burgerladen", en = "Burger Shop" },
		size = { 2, 2 }, cost = 600, buildTime = 15, rep = 4, icon = "🍔", price = 12, need = "food",
	},
	Currywurst = {
		category = "stall", name = { de = "Wurstbude (Currywurst)", en = "Currywurst Stand" },
		size = { 2, 2 }, cost = 500, buildTime = 12, rep = 3, icon = "🌭", price = 10, need = "food",
	},
	Pizza = {
		category = "stall", name = { de = "Pizzastand", en = "Pizza Stand" },
		size = { 2, 2 }, cost = 800, buildTime = 20, rep = 8, icon = "🍕", price = 12, need = "food",
	},
	Popcorn = {
		category = "stall", name = { de = "Popcornwagen", en = "Popcorn Cart" },
		size = { 2, 2 }, cost = 350, buildTime = 10, rep = 0, icon = "🍿", price = 7, need = "food",
	},
	Donut = {
		category = "stall", name = { de = "Donut-Bäckerei", en = "Donut Bakery" },
		size = { 2, 2 }, cost = 650, buildTime = 15, rep = 10, icon = "🍩", price = 9, need = "food",
	},
	Milkshake = {
		category = "stall", name = { de = "Milchshake-Bar", en = "Milkshake Bar" },
		size = { 2, 2 }, cost = 500, buildTime = 12, rep = 6, icon = "🥤", price = 9, need = "drink",
	},
	Cafe = {
		category = "stall", name = { de = "Café", en = "Café" },
		size = { 2, 2 }, cost = 550, buildTime = 12, rep = 4, icon = "☕", price = 8, need = "drink",
	},
	Restaurant = {
		category = "stall", name = { de = "Restaurant", en = "Restaurant" },
		size = { 5, 5 }, cost = 7000, buildTime = 600, rep = 15, icon = "🍝", price = 18, need = "food",
		seating = true,
	},
	BalloonStall = {
		category = "stall", name = { de = "Luftballonstand", en = "Balloon Stand" },
		size = { 2, 2 }, cost = 400, buildTime = 10, rep = 4, icon = "🎈", price = 5, need = "fun",
		description = {
			de = "Bunte Luftballons – Gäste werden fröhlicher",
			en = "Colorful balloons – guests get happier",
		},
	},
	Toilet = {
		category = "stall", name = { de = "Toilettenhäuschen", en = "Restroom Cottage" },
		size = { 2, 2 }, cost = 300, buildTime = 10, rep = 0, icon = "🚻", price = 0, need = "toilet",
		noVendor = true,
	},
	JanitorHut = {
		category = "deco", name = { de = "Hausmeister-Häuschen", en = "Janitor Hut" },
		size = { 2, 2 }, cost = 900, buildTime = 15, rep = 3, icon = "🧹", tags = { janitor = true },
	},
	ViewTower = {
		category = "stall", name = { de = "Aussichtsturm", en = "Observation Tower" },
		size = { 3, 3 }, cost = 6000, buildTime = 600, rep = 20, icon = "🗼", price = 5, need = "view",
		noVendor = true,
	},

	-- Belohnungen (nicht baubar, nur für Hand/Hotbar)
	CottonCandy = {
		category = "reward", name = { de = "Zuckerwatte", en = "Cotton Candy" },
		size = { 1, 1 }, cost = 0, buildTime = 0, rep = 0, icon = "🍭", need = "food",
	},

	-- Maskottchen (laufen im Park herum, nicht baubar; Auswahl im 🧸-Menü)
	MascotSunny = {
		category = "mascot", name = { de = "Sunny die Sonne", en = "Sunny the Sun" },
		size = { 1, 1 }, cost = 0, buildTime = 0, rep = 0, icon = "🌞",
	},
	MascotBruno = {
		category = "mascot", name = { de = "Bruno der Bär", en = "Bruno the Bear" },
		size = { 1, 1 }, cost = 0, buildTime = 0, rep = 0, icon = "🐻",
	},
	MascotCloudy = {
		category = "mascot", name = { de = "Cloudy das Wolkenschaf", en = "Cloudy the Cloud Sheep" },
		size = { 1, 1 }, cost = 0, buildTime = 0, rep = 0, icon = "☁️",
	},

	-- Wasser & Brücken
	Water = {
		category = "water", name = { de = "Wasser-Pinsel", en = "Water Brush" },
		size = { 1, 1 }, cost = 15, buildTime = 2, rep = 0, icon = "💧", water = true, tags = { water = true },
	},
	PondSmall = {
		category = "water", name = { de = "Runder Teich", en = "Round Pond" },
		size = { 3, 3 }, cost = 150, buildTime = 5, rep = 0, icon = "🫧", water = true, tags = { water = true, green = true },
	},
	PondLarge = {
		category = "water", name = { de = "Großer Seerosenteich", en = "Large Lily Pond" },
		size = { 5, 5 }, cost = 400, buildTime = 8, rep = 10, icon = "🪷", water = true, tags = { water = true, green = true },
	},
	BridgeWood = {
		category = "path", name = { de = "Holzbrücke", en = "Wooden Bridge" },
		size = { 1, 1 }, cost = 30, buildTime = 3, rep = 0, icon = "🌉", bridge = true,
	},
	BridgeStone = {
		category = "path", name = { de = "Steinbogenbrücke", en = "Stone Arch Bridge" },
		size = { 1, 3 }, cost = 150, buildTime = 5, rep = 10, icon = "🌁", bridge = true,
	},

	-- Fahrgeschäfte
	Carousel = {
		category = "ride", name = { de = "Kinderkarussell", en = "Kiddie Carousel" },
		size = { 4, 4 }, cost = 600, buildTime = 15, rep = 0, icon = "🎠",
		ticket = 12, capacity = 8, duration = 20, rideType = "Carousel",
	},
	Teacups = {
		category = "ride", name = { de = "Teetassenfahrt", en = "Teacup Ride" },
		size = { 5, 5 }, cost = 1500, buildTime = 60, rep = 5, icon = "☕",
		ticket = 15, capacity = 12, duration = 25, rideType = "Teacups",
	},
	JumpTower = {
		category = "ride", name = { de = "Frosch-Hüpfturm", en = "Froggy Hop Tower" },
		size = { 3, 3 }, cost = 1800, buildTime = 90, rep = 6, icon = "🐸",
		ticket = 12, capacity = 6, duration = 18, rideType = "JumpTower",
	},
	SwingShip = {
		category = "ride", name = { de = "Schaukelschiff", en = "Swinging Ship" },
		size = { 4, 6 }, cost = 9000, buildTime = 900, rep = 18, icon = "⛵",
		ticket = 30, capacity = 8, duration = 26, rideType = "SwingShip",
	},
	FerrisWheel = {
		category = "ride", name = { de = "Riesenrad", en = "Ferris Wheel" },
		size = { 6, 4 }, cost = 12000, buildTime = 1200, rep = 20, icon = "🎡",
		ticket = 35, capacity = 16, duration = 40, rideType = "FerrisWheel",
	},
	GiantSlide = {
		category = "ride", name = { de = "Riesenrutsche", en = "Giant Slide" },
		size = { 5, 12 }, cost = 18000, buildTime = 1500, rep = 25, icon = "🛝",
		ticket = 30, capacity = 5, duration = 8, rideType = "GiantSlide", lanes = true,
	},
	WaterSlide = {
		category = "ride", name = { de = "Wasserrutsche", en = "Water Slide" },
		size = { 4, 10 }, cost = 9000, buildTime = 600, rep = 12, icon = "🌊",
		ticket = 20, capacity = 2, duration = 9, rideType = "WaterSlide", lanes = true,
	},
	LogFlume = {
		category = "ride", name = { de = "Wildwasserbahn", en = "Log Flume" },
		size = { 10, 12 }, cost = 40000, buildTime = 3600, rep = 45, icon = "🛶",
		ticket = 55, capacity = 6, duration = 50, rideType = "LogFlume",
	},
	BowlingAlley = {
		category = "ride", name = { de = "Bowlingbahn", en = "Bowling Alley" },
		size = { 6, 10 }, cost = 14000, buildTime = 900, rep = 18, icon = "🎳",
		ticket = 25, capacity = 8, duration = 0, rideType = "Bowling", noGuests = true,
	},
	BumperCars = {
		category = "ride", name = { de = "Autoscooter-Arena", en = "Bumper Car Arena" },
		size = { 8, 6 }, cost = 25000, buildTime = 2700, rep = 35, icon = "🚗",
		ticket = 40, capacity = 6, duration = 60, rideType = "BumperCars", continuous = true,
	},
	WoodenCoaster = {
		category = "ride", name = { de = "Holzachterbahn", en = "Wooden Coaster" },
		size = { 14, 10 }, cost = 90000, buildTime = 10800, rep = 60, icon = "🎢",
		ticket = 80, capacity = 8, duration = 60, rideType = "WoodenCoaster",
	},
	InfernoDrop = {
		category = "ride", name = { de = "Inferno Drop", en = "Inferno Drop" },
		size = { 4, 4 }, cost = 60000, buildTime = 14400, rep = 0, icon = "🌋",
		ticket = 100, capacity = 8, duration = 22, rideType = "InfernoDrop",
		special = true, robux = 399, product = "InfernoDrop",
		description = {
			de = "Freifall durch einen beleuchteten Vulkanschacht",
			en = "Free fall through a glowing volcano shaft",
		},
	},
	ChainTower = {
		category = "ride", name = { de = "Himmels-Kettenkarussell", en = "Sky Swinger" },
		size = { 6, 6 }, cost = 50000, buildTime = 10800, rep = 0, icon = "🌀",
		ticket = 80, capacity = 12, duration = 26, rideType = "ChainTower",
		special = true, robux = 449, product = "ChainTower",
		description = {
			de = "Riesiges Kettenkarussell: fährt am Turm hoch, dreht sich, die Gondeln fliegen nach außen",
			en = "Giant swing ride: rises up the tower, spins, and the seats fly outward",
		},
	},
	KartTrack = {
		category = "ride", name = { de = "Große Kartbahn", en = "Grand Kart Circuit" },
		size = { 16, 12 }, cost = 75000, buildTime = 14400, rep = 0, icon = "🏎️",
		ticket = 40, capacity = 6, duration = 0, rideType = "Kart", noGuests = true,
		special = true, robux = 499, product = "KartTrack",
		description = {
			de = "Kartbahn mit Banden, Boxengasse, Tuning-Werkstatt, Tribüne und Bestzeiten – allein oder Rennen mit bis zu 6 Freunden",
			en = "Kart circuit with barriers, pit lane, tuning garage, grandstand and best times – solo or race up to 6 friends",
		},
	},
}

-- Reihenfolge für das Baumenü
Catalog.Order = {
	path = { "PathPaved", "PathGravel", "BridgeWood", "BridgeStone", "PathCobble", "PathBrick", "PathChecker", "PathWood", "PathRainbow", "PathStar", "PathMarble", "PathCandy" },
	deco = { "TreeOak", "TreePine", "Hedge", "FlowerBed", "Bench", "Bin", "Lamp", "Fountain", "TreePalm", "TreeGiant", "TreeCherry" },
	water = { "Water", "PondSmall", "PondLarge", "BridgeWood", "BridgeStone" },
	stall = { "Lemonade", "SnackStall", "IceCream", "Popcorn", "Currywurst", "Burger", "Milkshake", "Donut", "Pizza", "Cafe", "Restaurant", "BalloonStall", "Toilet", "Bin" },
	ride = { "Carousel", "Teacups", "JumpTower", "SwingShip", "ViewTower", "WaterSlide", "FerrisWheel", "GiantSlide", "BumperCars", "BowlingAlley", "LogFlume", "WoodenCoaster", "InfernoDrop", "ChainTower", "KartTrack" },
}

-- Aufbau des Baumenüs: Hauptkategorie -> Unterkategorie -> Bauteile
Catalog.Menu = {
	{ id = "path", icon = "🛤️", subs = {
		{ id = "ways", icon = "🟫", items = { "PathPaved", "PathGravel", "PathCobble", "PathWood" } },
		{ id = "tiles", icon = "🏁", items = { "PathBrick", "PathChecker", "PathRainbow", "PathStar", "PathMarble", "PathCandy" } },
		{ id = "bridges", icon = "🌉", items = { "BridgeWood", "BridgeStone" } },
	} },
	{ id = "water", icon = "💧", subs = {
		{ id = "ponds", icon = "🪷", items = { "PondSmall", "PondLarge" } },
		{ id = "paint_water", icon = "💧", items = { "Water" } },
		{ id = "bridges", icon = "🌉", items = { "BridgeWood", "BridgeStone" } },
	} },
	{ id = "nature", icon = "🌳", subs = {
		{ id = "trees", icon = "🌲", items = { "TreeOak", "TreePine", "TreePalm", "TreeCherry", "TreeGiant" } },
		{ id = "plants", icon = "🌷", items = { "FlowerBed", "Hedge" } },
		{ id = "furniture", icon = "🪑", items = { "Bench", "Bin", "Lamp" } },
		{ id = "fountains", icon = "⛲", items = { "Fountain" } },
	} },
	{ id = "service", icon = "🍟", subs = {
		{ id = "food", icon = "🍔", items = { "SnackStall", "Popcorn", "Currywurst", "Burger", "Donut", "Pizza", "IceCream" } },
		{ id = "drinks", icon = "🥤", items = { "Lemonade", "Milkshake", "Cafe" } },
		{ id = "dining", icon = "🍝", items = { "Restaurant" } },
		{ id = "gifts", icon = "🎈", items = { "BalloonStall" } },
		{ id = "facilities", icon = "🚻", items = { "Toilet", "Bin", "JanitorHut", "Bench" } },
	} },
	{ id = "rides", icon = "🎢", subs = {
		{ id = "rides_small", icon = "🎠", items = { "Carousel", "Teacups", "JumpTower" } },
		{ id = "rides_medium", icon = "🎡", items = { "SwingShip", "WaterSlide", "FerrisWheel", "GiantSlide", "BumperCars", "BowlingAlley" } },
		{ id = "rides_large", icon = "🎢", items = { "LogFlume", "WoodenCoaster" } },
		{ id = "attractions", icon = "🗼", items = { "ViewTower" } },
		{ id = "specials", icon = "🌋", items = { "InfernoDrop", "ChainTower", "KartTrack" } },
	} },
}

-- Eingangsportal (wird automatisch platziert, nicht kaufbar)
Catalog.Items.Entrance = {
	category = "system", name = { de = "Eingang", en = "Entrance" },
	size = { 4, 2 }, cost = 0, buildTime = 0, rep = 0, icon = "🚪",
}

function Catalog.Get(id)
	return Catalog.Items[id]
end

function Catalog.Name(id, lang)
	local item = Catalog.Items[id]
	if not item then
		return id
	end
	return item.name[lang] or item.name.de
end

-- Ebene für die Belegung: 1 = Boden/Wasser/Gebäude, 2 = Brücken, 3 = Möbel auf Wegen
-- Standardpreis (Ticket bei Fahrgeschäften, Verkaufspreis bei Ständen)
function Catalog.BasePrice(def)
	if not def then
		return 0
	end
	return def.ticket or def.price or 0
end

-- Höchster Preis, den der Besitzer einstellen darf
function Catalog.MaxPrice(def, factor)
	return math.max(Catalog.BasePrice(def) * (factor or 3), 5)
end

-- Aktueller Preis eines platzierten Items (eigener Preis oder Standard)
function Catalog.PriceOf(data)
	local def = Catalog.Get(data.id)
	if type(data.ticket) == "number" and data.ticket >= 0 then
		return data.ticket
	end
	return Catalog.BasePrice(def)
end

-- Kann der Besitzer hier einen Preis setzen?
function Catalog.HasPrice(def)
	return def ~= nil and (def.category == "ride" or (def.category == "stall" and def.price ~= nil))
end

function Catalog.Layer(id)
	local item = Catalog.Items[id]
	if not item then
		return 1
	end
	if item.overPath then
		return 3
	elseif item.bridge then
		return 2
	end
	return 1
end

-- Darf itemId auf ein Feld gebaut werden, auf dem schon otherId liegt?
function Catalog.CanStackOn(itemId, otherId)
	local item, other = Catalog.Items[itemId], Catalog.Items[otherId]
	if not item or not other then
		return false
	end
	if item.bridge then
		return other.water == true
	end
	if item.overPath then
		if item.anywhere then
			-- Laternen: auf Wege, Brücken, Wasser und Blumenbeete – nur nicht in Fahrgeschäfte/Stände
			return other.category == "path" or other.category == "water" or otherId == "FlowerBed"
		end
		return other.category == "path"
	end
	return false
end

function Catalog.IsAttraction(id)
	local item = Catalog.Items[id]
	return item ~= nil and (item.category == "ride" or item.category == "stall")
end

return Catalog
