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
	Carousel = 0,
	Teacups = 0,
	FerrisWheel = 0,
	BumperCars = 0,
	WoodenCoaster = 0,
	InfernoDrop = 0,
	SnackStall = 0,
	IceCream = 0,
	Lemonade = 0,
	Burger = 0,
	Currywurst = 0,
	Pizza = 0,
	Popcorn = 0,
	Donut = 0,
	Milkshake = 0,
	Toilet = 0,
	ViewTower = 0,
	Entrance = 0,
	TreeOak = 0,
	TreePine = 0,
	TreePalm = 0,
	TreeCherry = 0,
	TreeGiant = 0,
	Hedge = 0,
	FlowerBed = 0,
	Bench = 0,
	Bin = 0,
	Lamp = 0,
	Fountain = 0,
	Water = 0,
	PondSmall = 0,
	PondLarge = 0,
	BridgeWood = 0,
	BridgeStone = 0,
	PathPaved = 0,
	PathGravel = 0,
	PathWood = 0,
	PathCobble = 0,
	PathBrick = 0,
	PathChecker = 0,
	PathMarble = 0,
	PathRainbow = 0,
	PathStar = 0,
	PathCandy = 0,
}

-- Sound-Pakete (Audio-Assets aus tools/sounds/out). Ein Paket enthält viele Sounds hintereinander.
AssetIds.SoundSheets = {
	Sfx = 0, -- kurze Effekte (Klicks, Münzen, Bauen, Essen, Türen, Schreie ...)
	Loops = 0, -- Dauergeräusche (Fahrgeschäfte, Wasser, Vögel, Menschenmenge)
	Music = 0, -- Parkmusik und Fahrgeschäft-Melodien
}

return AssetIds
