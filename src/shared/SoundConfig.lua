--[[
	Einstellungen für alle Sounds: Lautstärke, Reichweite (3D) und zufällige Tonhöhe.

	Standard: Jeder Sound kommt aus den selbst gebauten Sound-Paketen (siehe SoundSheet.lua,
	Asset-IDs in AssetIds.SoundSheets). Willst du einen Sound durch einen anderen aus dem
	Roblox Creator Store ersetzen, trag ihn unten bei Override ein, z. B.
		Override = { coin = "rbxassetid://1234567890" }
	(In Studio: Toolbox -> Audio, Sound aussuchen, Rechtsklick -> "Copy Asset ID".)
	Gilt dann für genau diesen Sound; der Rest bleibt wie er ist.
]]

local SoundConfig = {}

SoundConfig.Override = {
	-- coin = "rbxassetid://0",
	-- music_park = "rbxassetid://0",
}

-- Klangkonzept: Die Sound-Pakete sind schon ausgepegelt (jede Kategorie gleich laut, alles in C-Dur).
-- Hier nur noch die Rangfolge: Musik als leiser Teppich < Dauergeräusche < Effekte < wichtige Momente.
-- volume: 0..1, min/max: 3D-Reichweite in Studs (nur für Sounds an Objekten), pitch: zufällige Abweichung (+/-)
SoundConfig.Sounds = {
	-- Bedienung (2D)
	ui_click = { volume = 0.35, pitch = 0.05 },
	ui_open = { volume = 0.4 },
	ui_close = { volume = 0.4 },
	ui_error = { volume = 0.45 },
	ui_confirm = { volume = 0.45 },
	ui_toast = { volume = 0.3 },
	ui_select = { volume = 0.35 },
	rename = { volume = 0.45 },

	-- Bauen
	place = { volume = 0.7, min = 10, max = 80, pitch = 0.06 },
	build_hammer = { volume = 0.6, min = 10, max = 70, pitch = 0.08 },
	build_done = { volume = 0.7, min = 15, max = 120 },
	demolish = { volume = 0.8, min = 12, max = 90, pitch = 0.05 },
	loop_construction = { volume = 0.35, min = 8, max = 55 },

	-- Geld & Fortschritt (2D, nur für den Spieler)
	coin = { volume = 0.35, pitch = 0.06 },
	coins_many = { volume = 0.5 },
	cash_register = { volume = 0.7, min = 8, max = 50, pitch = 0.04 },
	special_coin = { volume = 0.55 },
	level_up = { volume = 0.65 },
	purchase = { volume = 0.7 },
	unlock = { volume = 0.6 },

	-- Essen & Service
	eat_bite = { volume = 0.6, min = 5, max = 35, pitch = 0.1 },
	eat_finish = { volume = 0.5, min = 5, max = 30 },
	drink_slurp = { volume = 0.55, min = 5, max = 35, pitch = 0.08 },
	door_open = { volume = 0.6, min = 6, max = 45, pitch = 0.05 },
	door_close = { volume = 0.6, min = 6, max = 45, pitch = 0.05 },
	toilet_flush = { volume = 0.55, min = 6, max = 40, pitch = 0.05 },
	elevator_ding = { volume = 0.6, min = 8, max = 60 },
	loop_fryer = { volume = 0.25, min = 5, max = 28 },
	guest_happy = { volume = 0.35, min = 6, max = 40, pitch = 0.1 },

	-- Fahrgeschäfte
	ride_bell = { volume = 0.7, min = 12, max = 110 },
	ride_horn = { volume = 0.6, min = 15, max = 140 },
	ride_brake = { volume = 0.55, min = 10, max = 80, pitch = 0.05 },
	ride_whoosh = { volume = 0.6, min = 10, max = 90, pitch = 0.08 },
	scream_coaster = { volume = 0.85, min = 15, max = 160, pitch = 0.08 },
	scream_coaster2 = { volume = 0.85, min = 15, max = 160, pitch = 0.08 },
	scream_drop = { volume = 0.9, min = 15, max = 170, pitch = 0.06 },
	drop_release = { volume = 0.8, min = 15, max = 140 },
	bump = { volume = 0.6, min = 8, max = 70, pitch = 0.12 },
	splash = { volume = 0.6, min = 8, max = 60, pitch = 0.1 },
	loop_carousel = { volume = 0.25, min = 10, max = 60 },
	loop_teacups = { volume = 0.25, min = 10, max = 60 },
	loop_ferris = { volume = 0.3, min = 12, max = 80 },
	loop_bumper = { volume = 0.35, min = 12, max = 80 },
	loop_coaster_chain = { volume = 0.55, min = 12, max = 110 },
	loop_coaster_roll = { volume = 0.6, min = 14, max = 130 },
	loop_drop_lift = { volume = 0.45, min = 12, max = 110 },
	loop_lava = { volume = 0.3, min = 10, max = 70 },
	music_carousel = { volume = 0.45, min = 14, max = 80 },
	music_teacups = { volume = 0.42, min = 14, max = 75 },
	music_ferris = { volume = 0.4, min = 14, max = 80 },

	-- Fahrzeuge (Loop am Auto, PlaybackSpeed 0.8 Leerlauf bis 1.6 Vollgas, nur solange jemand fährt)
	engine_hatch = { volume = 0.32, min = 10, max = 80 },
	engine_sedan = { volume = 0.3, min = 10, max = 80 },
	engine_van = { volume = 0.34, min = 10, max = 80 },
	engine_suv = { volume = 0.33, min = 10, max = 80 },
	engine_kart = { volume = 0.36, min = 8, max = 70 },

	-- Natur & Atmosphäre
	loop_water = { volume = 0.3, min = 6, max = 45 },
	loop_fountain = { volume = 0.4, min = 8, max = 60 },
	loop_birds = { volume = 0.28, min = 8, max = 55 },
	loop_crowd = { volume = 0.0 }, -- Lautstärke regelt der Client je nach Gästezahl
	music_park = { volume = 0.3 },
	music_calm = { volume = 0.35 },
}

-- Ab wie vielen Gästen die Menschenmenge voll zu hören ist
SoundConfig.CROWD_FULL_GUESTS = 14
SoundConfig.CROWD_MAX_VOLUME = 0.25

-- Nicht jeder Baum/jedes Wasserfeld bekommt ein Dauergeräusch (spart Leistung)
SoundConfig.BIRD_CHANCE = 0.35 -- Anteil der Bäume mit Vogelgezwitscher (Riesen-Eiche immer)
SoundConfig.WATER_TILE_CHANCE = 0.25 -- Anteil der gemalten Wasserfelder mit Plätschern

return SoundConfig
