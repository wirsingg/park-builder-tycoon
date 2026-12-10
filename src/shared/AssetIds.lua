--[[
	Asset-IDs der hochgeladenen 3D-Modelle und Sound-Pakete.

	Solange hier 0 steht, nutzt das Spiel die alten Platzhalter-Modelle bzw. bleibt stumm.
	Die Zahlen trägt am einfachsten das Skript tools/upload_assets.py automatisch ein
	(Anleitung: README, Abschnitt "3D-Modelle und Sounds hochladen").
	Von Hand: Modell in Studio importieren, Rechtsklick -> "Save to Roblox", die Asset-ID hier eintragen.

	Alternative ohne IDs: Importierte Modelle (Name = Item-ID, z. B. "Carousel") in einen Ordner
	ReplicatedStorage/ParkModels legen. Das Spiel nimmt sie dann automatisch.
]]

local AssetIds = {}

-- 3D-Modelle (Model-Assets aus den FBX-Dateien in tools/blender/out/fbx)
AssetIds.Models = {
	Carousel = 80711990939164,
	Teacups = 95767096618845,
	FerrisWheel = 82627544355116,
	BumperCars = 138310949784897,
	WoodenCoaster = 137364093668959,
	InfernoDrop = 140220303204651,
	SnackStall = 96263013114366,
	IceCream = 74176799340809,
	Lemonade = 114173130582251,
	Burger = 128765233545857,
	Currywurst = 94837391974278,
	Pizza = 75906499491893,
	Popcorn = 79405222132194,
	Donut = 121274039756576,
	Milkshake = 100696454271877,
	Toilet = 135439817252264,
	ViewTower = 119684594544662,
	Entrance = 124327622945521,
	TreeOak = 118974211875329,
	TreePine = 107177111736628,
	TreePalm = 133539248645240,
	TreeCherry = 123152280454259,
	TreeGiant = 130375990696140,
	Hedge = 0, -- Runde 6 neu (verbindbar)
	FlowerBed = 0, -- Runde 5 neu (verbindbare Ränder)
	Bench = 113412717134034,
	Bin = 0, -- Runde 5 neu (Deckel geht auf)
	Lamp = 121814067099603,
	Fountain = 103802611942332,
	Water = 130982226755355,
	PondSmall = 127912192656219,
	PondLarge = 119652349208210,
	BridgeWood = 0, -- Runde 5 neu (verbindbare Geländer)
	BridgeStone = 0, -- Runde 5 neu (verbindbare Brüstung)
	PathPaved = 128742830388330,
	PathGravel = 89083332502914,
	PathWood = 77001038024835,
	PathCobble = 121551241034400,
	PathBrick = 115873489081574,
	PathChecker = 103291505119900,
	PathMarble = 76195014026329,
	PathRainbow = 109775283729643,
	PathStar = 129620798573057,
	PathCandy = 133422609346182,

	-- Neu (zweiter Upload)
	JanitorHut = 0,
	GiantSlide = 0,
	WaterSlide = 0,
	LogFlume = 0,
	Cafe = 0,
	Restaurant = 0,
	BowlingAlley = 0,

	-- Neu (dritter Upload)
	BalloonStall = 0,
	MascotSunny = 0,
	MascotBruno = 0,
	MascotCloudy = 0,

	-- Runde 5: neue Fahrgeschäfte
	ChainTower = 0,
	SwingShip = 0,
	JumpTower = 0,

	-- Runde 6
	Janitor = 0,
	ItemBalloon = 0,
	KartTrack = 0,

	-- Parkwelt (Zaun, Autos, Straße, Berge, Platz)
	MetalFence = 0,
	MetalFencePost = 0,
	CarHatch = 0,
	CarSedan = 0,
	CarVan = 0,
	CarSUV = 0,
	StreetLamp = 0,
	MountainA = 0,
	MountainB = 0,
	MountainC = 0,
	TunnelPortal = 0,
	TourBus = 0,
	BusStop = 0,
	VisitorCenter = 0,
	ForSaleSign = 0,
	MapBoard = 0,
}

-- Sound-Pakete (Audio-Assets aus tools/sounds/out). Ein Paket enthält viele Sounds hintereinander.
AssetIds.SoundSheets = {
	Sfx = 110578122355245, -- kurze Effekte (Klicks, Münzen, Bauen, Essen, Türen, Schreie ...)
	Loops = 116923333607507, -- Dauergeräusche (Fahrgeschäfte, Wasser, Vögel, Menschenmenge)
	Music = 109541245386483, -- Parkmusik und Fahrgeschäft-Melodien
	Ambient = 0, -- ruhige Hintergrundmusik (alt, steckt jetzt in Music2)
	-- Version 2: harmonisches Klangkonzept (C-Dur, gleiche Lautheit je Kategorie). Solange hier 0 steht,
	-- spielt Audio.lua automatisch die alten Pakete oben (SoundSheetV1.lua).
	Sfx2 = 0,
	Loops2 = 0,
	Music2 = 0,
}

return AssetIds
