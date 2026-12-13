--[[
	Zweisprachige Texte (Deutsch / Englisch).
	Platzhalter {1}, {2} ... werden durch Argumente ersetzt.
]]

local Localization = {}

local STRINGS = {
	-- HUD
	coins = { de = "Coins", en = "Coins" },
	reputation = { de = "Park-Level", en = "Park Level" },
	guests = { de = "Gäste", en = "Guests" },
	rating = { de = "Bewertung", en = "Rating" },
	build = { de = "Bauen", en = "Build" },
	visit = { de = "Besuchen", en = "Visit" },
	home = { de = "Mein Park", en = "My Park" },
	language = { de = "English", en = "Deutsch" },
	close = { de = "Schließen", en = "Close" },

	-- Kategorien
	cat_path = { de = "Wege & Böden", en = "Paths & Floors" },
	cat_deco = { de = "Deko", en = "Decor" },
	cat_stall = { de = "Stände & Service", en = "Stalls & Service" },
	cat_water = { de = "Wasser", en = "Water" },
	cat_ride = { de = "Fahrgeschäfte", en = "Rides" },

	-- Bauen
	rotate = { de = "Drehen", en = "Rotate" },
	place = { de = "Platzieren", en = "Place" },
	done = { de = "Fertig", en = "Done" },
	demolish = { de = "Abreißen", en = "Demolish" },
	build_hint_pc = {
		de = "Klicken = platzieren (Wege/Hecken: gedrückt ziehen) · R = drehen · WASD = Karte · Mausrad = Zoom · Q = beenden",
		en = "Click = place (paths/hedges: drag) · R = rotate · WASD = map · wheel = zoom · Q = exit",
	},
	build_hint_touch = {
		de = "Wischen = Karte · 2 Finger = Zoom + Drehen · Wege/Hecken: halten und ziehen · ✔ platzieren",
		en = "Swipe = map · 2 fingers = zoom + turn · paths/hedges: hold and drag · ✔ place",
	},
	demolish_hint = {
		de = "Tippe ein Bauteil an, um es abzureißen ({1} % zurück)",
		en = "Tap an item to demolish it ({1} % refund)",
	},
	needs_rep = { de = "🔒 Ab Park-Level {1}", en = "🔒 From Park Level {1}" },
	build_time = { de = "Bauzeit {1}", en = "Build {1}" },
	ticket = { de = "Ticket", en = "Ticket" },
	price = { de = "Preis", en = "Price" },
	owned = { de = "Gekauft", en = "Owned" },
	buy_robux = { de = "Kaufen {1} R$", en = "Buy {1} R$" },
	free_place = { de = "1. Platzierung gratis", en = "1st placement free" },

	-- Verwalten
	status = { de = "Status", en = "Status" },
	under_construction = { de = "Im Bau: {1}", en = "Building: {1}" },
	open = { de = "Geöffnet", en = "Open" },
	instant_finish = { de = "Sofort fertig ({1} R$)", en = "Finish now ({1} R$)" },
	sell_for = { de = "Abreißen (+{1})", en = "Demolish (+{1})" },
	ticket_price = { de = "Ticketpreis (Gäste + Besucher)", en = "Ticket price (guests + visitors)" },
	sell_price = { de = "Verkaufspreis (Gäste + Besucher)", en = "Selling price (guests + visitors)" },
	price_default = { de = "Standard: {1}", en = "Default: {1}" },
	price_hint_high = { de = "😟 Zu teuer – manche Gäste gehen weiter", en = "😟 Too expensive – some guests walk away" },
	price_hint_low = { de = "😄 Günstig – Gäste freuen sich", en = "😄 Cheap – guests are happy" },
	price_hint_ok = { de = "🙂 Fairer Preis", en = "🙂 Fair price" },
	litter_pick = { de = "Aufheben", en = "Pick up" },
	msg_litter_picked = { de = "🧹 Danke fürs Aufräumen! +{1} 🪙", en = "🧹 Thanks for cleaning up! +{1} 🪙" },
	msg_trash_bin = { de = "🗑️ Ab in den Mülleimer!", en = "🗑️ Into the bin!" },
	msg_trash_dropped = { de = "😬 Kein Mülleimer in der Nähe – der Müll liegt jetzt auf dem Weg.", en = "😬 No bin nearby – the trash is now on the path." },
	cap_wellbeing = { de = "Wohlfühlen", en = "Comfort" },
	help_wellbeing = { de = "💚 Wohlfühlen: Wie sauber und gemütlich dein Park ist. Müll auf den Wegen, fehlende Toiletten oder Mülleimer senken den Wert – dann gibt es mehr 😞. Müll antippen = aufheben (+2 🪙), ein Hausmeister-Häuschen räumt automatisch auf.", en = "💚 Comfort: how clean and cosy your park is. Trash on paths, missing restrooms or bins lower it – guests get grumpy 😞. Tap trash to pick it up (+2 🪙); a Janitor Hut cleans automatically." },
	toilet_busy = { de = "🚻 Besetzt…", en = "🚻 Occupied…" },
	free_ride = { de = "Gratis", en = "Free" },
	construction = { de = "Baustelle", en = "Construction" },

	-- Fahrten
	ride_prompt = { de = "Einsteigen", en = "Ride" },
	ride_prompt_paid = { de = "Einsteigen ({1} Coins)", en = "Ride ({1} coins)" },
	ride_running = { de = "Fahrt läuft – gleich geht's wieder los!", en = "Ride in progress – next one soon!" },
	ride_full = { de = "Alle Plätze belegt.", en = "All seats taken." },
	ride_closed = { de = "Noch im Bau.", en = "Still under construction." },
	ride_boarding = { de = "Gleich geht's los!", en = "Starting soon!" },
	ride_camera = { de = "Kamera", en = "Camera" },
	ride_leave = { de = "Aussteigen", en = "Get off" },
	slide_go = { de = "Los!", en = "Go!" },
	slide_solo_prompt = { de = "Allein rutschen", en = "Slide alone" },
	slide_solo_prompt_paid = { de = "Allein rutschen ({1} Coins)", en = "Slide alone ({1} coins)" },
	slide_party_prompt = { de = "Gruppe rutschen 🎉", en = "Group slide 🎉" },
	slide_party_prompt_paid = { de = "Gruppe rutschen 🎉 ({1} Coins)", en = "Group slide 🎉 ({1} coins)" },
	slide_solo = { de = "🛝 Gleich geht's los!", en = "🛝 Here you go!" },
	slide_party_joined = { de = "🎉 Du bist in der Rutsch-Gruppe! Warte auf Freunde oder tippe „Los!“.", en = "🎉 You joined the slide group! Wait for friends or tap “Go!”." },
	-- Kartbahn
	kart_solo = { de = "Allein fahren 🏎️ ({1} Coins)", en = "Drive alone 🏎️ ({1} coins)" },
	kart_solo_free = { de = "Allein fahren 🏎️", en = "Drive alone 🏎️" },
	kart_race = { de = "Rennen fahren 🏁 ({1} Coins)", en = "Race 🏁 ({1} coins)" },
	kart_race_free = { de = "Rennen fahren 🏁", en = "Race 🏁" },
	kart_tuning = { de = "Tuning-Werkstatt 🔧", en = "Tuning garage 🔧" },
	kart_tuning_free = { de = "Tuning-Werkstatt 🔧", en = "Tuning garage 🔧" },
	kart_busy_race = { de = "Gerade läuft ein Rennen. Warte kurz, bis es vorbei ist!", en = "A race is on. Wait until it is over!" },
	kart_busy_practice = { de = "Gerade wird frei trainiert. Steig mit „Allein fahren“ ein!", en = "Free practice is on. Join with “Drive alone”!" },
	kart_race_joined = { de = "🏁 Du stehst in der Startaufstellung! Warte auf Mitfahrer oder tippe „Los!“ (ab 2 Fahrern).", en = "🏁 You are on the grid! Wait for others or tap “Go!” (2+ drivers)." },
	kart_practice_over = { de = "⌛ Trainingszeit vorbei. Gut gefahren!", en = "⌛ Practice time is over. Well driven!" },
	kart_finished = { de = "🏁 Im Ziel!", en = "🏁 Finished!" },
	kart_finished_short = { de = "Im Ziel", en = "Finished" },
	msg_kart_bought = { de = "🔧 Gekauft und eingebaut!", en = "🔧 Bought and fitted!" },
	kart_go = { de = "LOS!", en = "GO!" },
	kart_lobby = { de = "{1}/6 Fahrer · Start ab 2 mit „Los!“", en = "{1}/6 drivers · start with “Go!” (2+)" },
	kart_best_last = { de = "Beste: {1}   Letzte: {2}", en = "Best: {1}   Last: {2}" },
	kart_results = { de = "Ergebnis", en = "Results" },
	kart_record = { de = "Neue Bestzeit: {1}", en = "New best lap: {1}" },
	kart_lap = { de = "Runde {1}/{2}", en = "Lap {1}/{2}" },
	kart_lap_n = { de = "Runde {1}", en = "Lap {1}" },
	kart_pos = { de = "Platz {1}/{2}", en = "P{1}/{2}" },
	kart_practice = { de = "Training", en = "Practice" },
	kart_tuning_title = { de = "Tuning", en = "Tuning" },
	kart_tab_engine = { de = "🔥 Motor", en = "🔥 Engine" },
	kart_tab_tire = { de = "⚫ Reifen", en = "⚫ Tires" },
	kart_tab_skin = { de = "🎨 Lack", en = "🎨 Paint" },
	kart_current = { de = "Dein Kart: {1} PS · {2} ccm · bis {3} km/h · Grip {4} %", en = "Your kart: {1} hp · {2} cc · up to {3} km/h · grip {4} %" },
	kart_tuning_note = { de = "Gekaufte Teile gehören dir für immer und gelten auf jeder Kartbahn.", en = "Parts you buy are yours forever and work on every kart track." },
	kart_engine_desc = { de = "{1} PS\nbis {2} km/h", en = "{1} hp\nup to {2} km/h" },
	kart_grip = { de = "Grip {1} %\nbesser in Kurven", en = "Grip {1} %\nbetter in corners" },
	kart_tire_T1 = { de = "Standard", en = "Standard" },
	kart_tire_T2 = { de = "Sport", en = "Sport" },
	kart_tire_T3 = { de = "Rennslicks", en = "Racing slicks" },
	kart_skin_Red = { de = "Rot", en = "Red" },
	kart_skin_Blue = { de = "Blau", en = "Blue" },
	kart_skin_Lime = { de = "Limette", en = "Lime" },
	kart_skin_Orange = { de = "Orange", en = "Orange" },
	kart_skin_Purple = { de = "Lila", en = "Purple" },
	kart_skin_Pink = { de = "Pink", en = "Pink" },
	kart_skin_Black = { de = "Schwarz", en = "Black" },
	kart_skin_Gold = { de = "Gold", en = "Gold" },
	kart_equipped = { de = "Eingebaut", en = "Fitted" },
	kart_equip = { de = "Einbauen", en = "Fit" },
	bowl_solo = { de = "Allein bowlen ({1} Coins)", en = "Bowl alone ({1} coins)" },
	bowl_solo_free = { de = "Allein bowlen", en = "Bowl alone" },
	bowl_party = { de = "Mit Freunden bowlen 🎉 ({1} Coins)", en = "Bowl with friends 🎉 ({1} coins)" },
	bowl_party_free = { de = "Mit Freunden bowlen 🎉", en = "Bowl with friends 🎉" },
	bowl_busy = { de = "Auf dieser Bahn wird gerade gespielt.", en = "This lane is busy." },
	bowl_already = { de = "Du spielst schon Bowling.", en = "You are already bowling." },
	bowl_party_joined = { de = "🎉 Du bist in der Bowling-Gruppe! Warte auf Freunde oder tippe „Los!“.", en = "🎉 You joined the bowling group! Wait for friends or tap “Go!”." },
	bowl_winner = { de = "🏆 {1} gewinnt mit {2} Punkten!", en = "🏆 {1} wins with {2} points!" },
	bowl_done = { de = "🎳 Fertig! Du hast {2} Punkte.", en = "🎳 Done! You scored {2} points." },
	bowl_strike = { de = "🎳 STRIKE! +10 Bonus", en = "🎳 STRIKE! +10 bonus" },
	bowl_strike_other = { de = "🎳 {1} hat einen Strike!", en = "🎳 {1} got a strike!" },
	bowl_spare = { de = "🎳 Spare! +5 Bonus", en = "🎳 Spare! +5 bonus" },
	bowl_pins = { de = "🎳 {1} Pins!", en = "🎳 {1} pins!" },
	bowl_frame = { de = "Runde {1}/{2} · Wurf {3}", en = "Frame {1}/{2} · Throw {3}" },
	bowl_wait = { de = "Warte auf Mitspieler {1}/4 · {2} s", en = "Waiting for players {1}/4 · {2} s" },
	bowl_your_turn = { de = "Du bist dran! Tippe, wenn der Pfeil in der Mitte ist.", en = "Your turn! Tap when the arrow is in the middle." },
	bowl_turn_of = { de = "{1} ist dran …", en = "{1} is bowling …" },
	bowl_throw = { de = "Werfen!", en = "Throw!" },
	bowl_leave = { de = "Aufhören", en = "Quit" },
	bowl_game_over = { de = "Spiel vorbei", en = "Game over" },
	sound_title = { de = "Ton-Einstellungen", en = "Sound settings" },
	sound_music = { de = "🎵 Hintergrundmusik", en = "🎵 Background music" },
	sound_rides = { de = "🎢 Fahrgeschäfte", en = "🎢 Rides" },
	sound_effects = { de = "✨ Effekte (Klicks, Münzen, Essen …)", en = "✨ Effects (clicks, coins, food …)" },
	paid_ticket = { de = "Ticket bezahlt: {1} Coins", en = "Ticket paid: {1} coins" },

	-- Währungen & Anzeige
	cap_coins = { de = "Park-Coins", en = "Park Coins" },
	cap_special = { de = "Special Coins", en = "Special Coins" },
	cap_rep = { de = "Park-Level", en = "Park Level" },
	cap_guests = { de = "Gäste im Park", en = "Guests" },
	cap_rating = { de = "Park-Bewertung", en = "Park Rating" },
	cap_smileys = { de = "Smileys", en = "Smileys" },
	help_title = { de = "Was bedeutet was?", en = "What does what mean?" },
	help_coins = { de = "🪙 Park-Coins = dein Spielgeld. Damit kaufst du Wege, Deko, Stände und Fahrgeschäfte. Du verdienst sie, wenn Gäste Tickets und Essen bezahlen – auch während du offline bist.", en = "🪙 Park Coins = your game money. Buy paths, decor, stalls and rides with them. You earn them when guests pay for tickets and food – even while you are offline." },
	help_special = { de = "💎 Special Coins: Premium-Währung. Damit stellst du Baustellen sofort fertig. Start: 10. Aufladen mit ➕.", en = "💎 Special Coins: premium currency to finish construction instantly. Start: 10. Top up with ➕." },
	help_rep = { de = "🏅 Park-Level = wie beliebt dein Park ist. Jeder zufriedene Gast bringt +1. Das Level wird NICHT ausgegeben – es schaltet neue Baupläne frei (z. B. Riesenrad ab Park-Level 40).", en = "🏅 Park Level = how popular your park is. Every happy guest gives +1. It is NOT spent – it unlocks new blueprints (e.g. Ferris Wheel from Park Level 40)." },
	help_guests = { de = "👥 Gäste: so viele NPC-Besucher sind gerade in deinem Park.", en = "👥 Guests: how many NPC visitors are in your park right now." },
	help_rating = { de = "🏆 Bewertung (0–100 %): Vielfalt an Fahrgeschäften, Ständen, Deko, Bänken, Mülleimern, Toiletten und Wasser.", en = "🏆 Rating (0–100 %): variety of rides, stalls, decor, benches, bins, restrooms and water." },
	help_smileys = { de = "😊 Smileys: Zufriedene Gäste sammeln Smileys: 100 😊 = +0,5 💎. Unzufriedene geben 😞: 100 😞 = −1 💎. Tipp: Wege, Bänke, Mülleimer, Toiletten!", en = "😊 Happy guests give smileys: 100 😊 = +0.5 💎. Unhappy ones give 😞: 100 😞 = −1 💎. Tip: paths, benches, bins, restrooms!" },
	shop_title = { de = "Special Coins aufladen", en = "Top up Special Coins" },
	finish_with_special = { de = "⚡ Sofort fertig ({1} 💎)", en = "⚡ Finish now ({1} 💎)" },
	msg_need_special_coins = { de = "Nicht genug Special Coins – lade auf mit ➕.", en = "Not enough Special Coins – top up with ➕." },
	msg_special_coins_added = { de = "+{1} 💎 Special Coins!", en = "+{1} 💎 Special Coins!" },
	msg_smiley_bonus = { de = "100 😊 gesammelt: +0,5 💎!", en = "100 😊 collected: +0.5 💎!" },
	msg_smiley_penalty = { de = "100 😞 erreicht: −1 💎. Mach deine Gäste glücklicher!", en = "100 😞 reached: −1 💎. Make your guests happier!" },
	msg_need_water = { de = "Brücken nur auf freiem Boden oder über Wasser.", en = "Bridges only on free ground or over water." },
	tower_up = { de = "Aufzug nach oben", en = "Elevator up" },
	tower_down = { de = "Aufzug nach unten", en = "Elevator down" },
	toilet_use = { de = "Benutzen", en = "Use" },
	msg_toilet = { de = "Ahh, erleichtert! 🧻", en = "Ahh, relieved! 🧻" },
	msg_toilet_paid = { de = "Toilette: {1} Coins bezahlt", en = "Restroom: paid {1} coins" },

	-- Baumenü
	back = { de = "◀ Zurück", en = "◀ Back" },
	build_root = { de = "Bauen", en = "Build" },
	cost = { de = "Kosten", en = "Cost" },
	level_req = { de = "🏅 Park-Level {1}", en = "🏅 Park Level {1}" },
	level_ok = { de = "✅ Level erreicht", en = "✅ Level reached" },
	reason_level = { de = "🔒 Park-Level {1} nötig (du: {2})", en = "🔒 Park Level {1} needed (you: {2})" },
	reason_coins = { de = "🪙 Dir fehlen {1} Coins", en = "🪙 You need {1} more coins" },
	menu_path = { de = "Wege & Böden", en = "Paths & Floors" },
	menu_water = { de = "Wasser", en = "Water" },
	menu_nature = { de = "Natur & Deko", en = "Nature & Decor" },
	menu_service = { de = "Essen & Service", en = "Food & Service" },
	menu_rides = { de = "Fahrgeschäfte", en = "Rides" },
	menu_demolish = { de = "Abreißen", en = "Demolish" },
	sub_ways = { de = "Wege", en = "Paths" },
	sub_tiles = { de = "Fliesen & Muster", en = "Tiles & Patterns" },
	sub_bridges = { de = "Brücken", en = "Bridges" },
	sub_ponds = { de = "Teiche", en = "Ponds" },
	sub_paint_water = { de = "Wasser malen", en = "Paint water" },
	sub_trees = { de = "Bäume", en = "Trees" },
	sub_plants = { de = "Blumen & Hecken", en = "Flowers & Hedges" },
	sub_furniture = { de = "Bänke & Licht", en = "Benches & Lights" },
	sub_fountains = { de = "Brunnen", en = "Fountains" },
	sub_food = { de = "Essen", en = "Food" },
	sub_drinks = { de = "Getränke", en = "Drinks" },
	sub_dining = { de = "Restaurant", en = "Dining" },
	sub_facilities = { de = "Toiletten & Sauberkeit", en = "Restrooms & Cleanliness" },
	sub_rides_small = { de = "Klein", en = "Small" },
	sub_rides_medium = { de = "Mittel", en = "Medium" },
	sub_rides_large = { de = "Groß", en = "Large" },
	sub_attractions = { de = "Attraktionen", en = "Attractions" },
	sub_specials = { de = "Specials", en = "Specials" },

	-- Willkommen
	welcome_title = { de = "Willkommen in deinem Freizeitpark!", en = "Welcome to your theme park!" },
	welcome_coins = { de = "🪙 Park-Coins – dein Spielgeld. Damit baust du alles. Gäste bezahlen dich mit Park-Coins.", en = "🪙 Park Coins – your game money. You build everything with them. Guests pay you in Park Coins." },
	welcome_stars = { de = "🏅 Park-Level – steigt durch zufriedene Gäste und schaltet neue Baupläne frei. Es wird nie ausgegeben.", en = "🏅 Park Level – rises with happy guests and unlocks new blueprints. It is never spent." },
	welcome_special = { de = "💎 Special Coins – damit werden Baustellen sofort fertig.", en = "💎 Special Coins – finish construction instantly." },
	welcome_start = { de = "Tipp: 🔨 Bauen → Fahrgeschäfte → Kinderkarussell, dann Wege bis zum Karussell legen.", en = "Tip: 🔨 Build → Rides → Kiddie Carousel, then lay paths up to it." },
	lets_go = { de = "Los geht's!", en = "Let's go!" },

	-- Namen
	rename = { de = "✏️ Umbenennen", en = "✏️ Rename" },
	rename_park = { de = "Park benennen", en = "Name your park" },
	rename_item = { de = "Schild beschriften", en = "Name this sign" },
	rename_placeholder = { de = "Neuer Name …", en = "New name …" },
	save = { de = "Speichern", en = "Save" },
	cancel = { de = "Abbrechen", en = "Cancel" },
	msg_renamed = { de = "Name gespeichert: {1}", en = "Name saved: {1}" },
	msg_name_invalid = { de = "Dieser Name geht leider nicht.", en = "That name is not allowed." },
	tap_to_rename = { de = "✏️ Antippen zum Umbenennen", en = "✏️ Tap to rename" },
	default_park_name = { de = "Park von {1}", en = "{1}'s Park" },
	drag_hint = { de = "Objekt mit dem Finger ziehen · Knöpfe zum Drehen", en = "Drag the object with your finger · buttons to rotate" },

	-- Stände
	stall_prompt = { de = "Kaufen", en = "Buy" },
	ride_continuous = { de = "🚗 Los geht's! Du hast {1} Sekunden.", en = "🚗 Let's go! You have {1} seconds." },
	ride_time_up = { de = "⏱️ Deine Fahrzeit ist um. Neues Ticket = neue Runde!", en = "⏱️ Your time is up. New ticket = new round!" },
	stall_prompt_paid = { de = "Kaufen ({1} Coins)", en = "Buy ({1} coins)" },
	msg_bought_food = { de = "Guten Appetit! Tippe unten auf das Essen zum Abbeißen.", en = "Enjoy! Tap the food below to take a bite." },
	msg_hands_full = { de = "Beide Hände sind voll – iss erst etwas auf.", en = "Both hands are full – eat something first." },
	hand_right = { de = "Rechts", en = "Right" },
	hand_left = { de = "Links", en = "Left" },
	hand_empty = { de = "frei", en = "empty" },
	msg_yum = { de = "Mmmh, lecker!", en = "Yum!" },

	-- Besuchen
	visit_title = { de = "Parks besuchen", en = "Visit parks" },
	visit_here = { de = "Auf diesem Server", en = "On this server" },
	visit_favorites = { de = "Favoriten", en = "Favorites" },
	visit_random = { de = "Zufälliger Park", en = "Random park" },
	go = { de = "Hingehen", en = "Go" },
	teleport = { de = "Besuchen", en = "Visit" },
	park_of = { de = "Park von {1}", en = "{1}'s Park" },
	your_park = { de = "Dein Park", en = "Your Park" },
	favorite_add = { de = "☆ Favorit", en = "☆ Favorite" },
	favorite_remove = { de = "★ Favorit", en = "★ Favorite" },
	no_favorites = { de = "Noch keine Favoriten.", en = "No favorites yet." },
	visit_copy = { de = "Besuchskopie", en = "Visit copy" },

	-- Meldungen
	msg_not_enough_coins = { de = "Nicht genug Coins!", en = "Not enough coins!" },
	msg_needs_rep = { de = "Dafür brauchst du Park-Level {1}. Zufriedene Gäste lassen dein Level steigen.", en = "You need Park Level {1}. Happy guests raise your level." },
	msg_blocked = { de = "Hier ist kein Platz.", en = "No space here." },
	msg_not_owner = { de = "Das ist nicht dein Park.", en = "This is not your park." },
	msg_placed = { de = "{1} wird gebaut!", en = "{1} is being built!" },
	msg_finished = { de = "{1} ist fertig! 🎉", en = "{1} is finished! 🎉" },
	msg_sold = { de = "Abgerissen: +{1} Coins", en = "Demolished: +{1} coins" },
	msg_need_special = { de = "Kaufe zuerst das Baurecht.", en = "Buy the build right first." },
	msg_special_bought = { de = "{1} freigeschaltet!", en = "{1} unlocked!" },
	msg_product_missing = {
		de = "Dieser Robux-Artikel ist noch nicht eingerichtet.",
		en = "This Robux item is not set up yet.",
	},
	msg_studio_free = {
		de = "Studio-Test: Kauf kostenlos ausgeführt.",
		en = "Studio test: purchase granted for free.",
	},
	msg_visit_failed = { de = "Besuch nicht möglich: {1}", en = "Visit failed: {1}" },
	msg_no_parks = { de = "Gerade kein Park gefunden.", en = "No park found right now." },
	msg_fav_added = { de = "Zu Favoriten hinzugefügt.", en = "Added to favorites." },
	msg_fav_removed = { de = "Aus Favoriten entfernt.", en = "Removed from favorites." },
	msg_no_plot = { de = "Kein freies Grundstück auf diesem Server.", en = "No free plot on this server." },
	msg_visitor_paid = { de = "Ein Besucher hat {1} Coins bezahlt!", en = "A visitor paid {1} coins!" },
	msg_pending = { de = "Besucher haben dir {1} Coins gezahlt!", en = "Visitors paid you {1} coins!" },
	msg_rep_up = { de = "+{1} Park-Level", en = "+{1} Park Level" },
	msg_need_path = {
		de = "Tipp: Verbinde Attraktionen mit Wegen, damit Gäste sie erreichen.",
		en = "Tip: Connect attractions with paths so guests can reach them.",
	},
	msg_saved_off = {
		de = "Speichern ist in Studio aus. Aktiviere 'Studio Access to API Services'.",
		en = "Saving is off in Studio. Enable 'Studio Access to API Services'.",
	},
	msg_cannot_remove = { de = "Das kann nicht abgerissen werden.", en = "This cannot be removed." },

	-- Robux-Shop (Runde 7)
	msg_coins_added = { de = "+{1} 🪙 Park-Coins!", en = "+{1} 🪙 Park Coins!" },
	msg_boost_on = { de = "🚀 2× Einnahmen für {1} Min. aktiv!", en = "🚀 2× income active for {1} min!" },
	msg_boost_off = { de = "Der 2×-Boost ist abgelaufen.", en = "The 2× boost has ended." },
	msg_unlocked = { de = "🔓 {1} freigeschaltet!", en = "🔓 {1} unlocked!" },
	msg_unlock_fallback = { de = "🔓 +{1} Park-Level!", en = "🔓 +{1} Park Level!" },
	msg_pass_on = { de = "🎉 {1} ist jetzt aktiv!", en = "🎉 {1} is now active!" },
	msg_vip_daily = { de = "👑 VIP-Tagesbonus: +{1} 💎", en = "👑 VIP daily bonus: +{1} 💎" },
	shop_main = { de = "Shop", en = "Shop" },
	shop_tab_coins = { de = "🪙 Park-Coins", en = "🪙 Park Coins" },
	shop_tab_special = { de = "💎 Special Coins", en = "💎 Special Coins" },
	shop_tab_boosts = { de = "🚀 Boosts & Pässe", en = "🚀 Boosts & Passes" },
	shop_coins_info = { de = "Park-Coins brauchst du zum Bauen. Du kannst sie verdienen oder hier direkt kaufen.", en = "You need Park Coins to build. Earn them or buy them here." },
	shop_boosts_info = { de = "Boosts gelten eine Zeit lang, Pässe für immer.", en = "Boosts last a while, passes last forever." },
	pack_bonus = { de = "🎁 +{1} % Bonus", en = "🎁 +{1}% bonus" },
	pack_best = { de = "⭐ Bester Wert", en = "⭐ Best value" },
	pack_popular = { de = "🔥 Beliebt", en = "🔥 Popular" },
	shop_owned = { de = "✅ Hast du", en = "✅ Owned" },
	shop_robux_note = { de = "Bezahlt wird mit Robux. Roblox fragt vor jedem Kauf nach.", en = "Paid with Robux. Roblox asks before every purchase." },
	boost_name = { de = "2× Einnahmen", en = "2× income" },
	boost_desc = { de = "{1} Min. doppelte Park-Coins (stapelbar)", en = "{1} min of double Park Coins (stacks)" },
	boost_left = { de = "🚀 noch {1}", en = "🚀 {1} left" },
	pass_DoubleCoins = { de = "Doppelte Coins", en = "Double Coins" },
	pass_FastBuild = { de = "Schnellbau", en = "Fast Build" },
	pass_VIP = { de = "VIP", en = "VIP" },
	pass_OfflineVault = { de = "Offline-Tresor", en = "Offline Vault" },
	passdesc_DoubleCoins = { de = "Für immer 2× Einnahmen", en = "2× income forever" },
	passdesc_FastBuild = { de = "Alle Bauzeiten halbiert", en = "All build times halved" },
	passdesc_VIP = { de = "+25 % Einnahmen, +1 💎 pro Tag", en = "+25% income, +1 💎 per day" },
	passdesc_OfflineVault = { de = "Offline-Einnahmen bis 24 Std.", en = "Offline income up to 24 h" },
	buy_coins_btn = { de = "🪙 +{1} für {2} R$", en = "🪙 +{1} for {2} R$" },
	unlock_btn = { de = "🔓 Freischalten {1} R$", en = "🔓 Unlock {1} R$" },
	unlocked_tag = { de = "🔓 Freigeschaltet", en = "🔓 Unlocked" },

	-- Offline
	offline_title = { de = "Willkommen zurück!", en = "Welcome back!" },
	offline_body = {
		de = "Während du weg warst ({1}), haben Gäste dir {2} 🪙 Park-Coins und +{3} Park-Level gebracht.",
		en = "While you were away ({1}), guests brought you {2} 🪙 Park Coins and +{3} Park Level.",
	},
	offline_cap = { de = "Maximal {1} Std. werden angerechnet.", en = "Up to {1} h are counted." },
	offline_vault = { de = "Offline-Tresor (24 Std.)", en = "Offline Vault (24 h)" },
	collect = { de = "Einsammeln", en = "Collect" },

	welcome = {
		de = "Willkommen in deinem Park! Tippe auf 'Bauen' und starte mit einem Kinderkarussell.",
		en = "Welcome to your park! Tap 'Build' and start with a Kiddie Carousel.",
	},

	-- Luftballonstand
	sub_gifts = { de = "Ballons & Spaß", en = "Balloons & Fun" },
	msg_balloon_away = { de = "🎈 Tschüss, Ballon! Er fliegt in den Himmel.", en = "🎈 Bye, balloon! It floats into the sky." },

	-- Maskottchen
	mascots = { de = "Maskottchen", en = "Mascots" },
	mascots_title = { de = "Park-Maskottchen", en = "Park Mascots" },
	mascots_hint = {
		de = "Dein Maskottchen hüpft durch den Park, macht Gäste froh und stellt Quizfragen.",
		en = "Your mascot hops through the park, cheers up guests and asks quiz questions.",
	},
	mascot_active = { de = "✅ Läuft im Park", en = "✅ In your park" },
	mascot_rest = { de = "😴 Pause machen", en = "😴 Take a break" },
	mascot_choose = { de = "👉 Auswählen", en = "👉 Choose" },
	mascot_need_level = { de = "Park-Level {1}", en = "Park Level {1}" },
	mascot_free = { de = "🎁 Gratis holen", en = "🎁 Get for free" },
	mascot_talk = { de = "Quiz spielen", en = "Play quiz" },
	msg_mascot_unlocked = { de = "🧸 {1} ist jetzt in deinem Park!", en = "🧸 {1} is now in your park!" },
	msg_mascot_level = { de = "🔒 Dafür brauchst du Park-Level {1}.", en = "🔒 You need Park Level {1} for this." },

	-- Quiz
	quiz_asks = { de = "fragt dich:", en = "asks you:" },
	quiz_correct = { de = "🎉 Richtig! Du bekommst {1}", en = "🎉 Correct! You get {1}" },
	quiz_wrong = { de = "Fast! Richtig wäre: {1}", en = "Almost! The answer is: {1}" },
	quiz_expired = { de = "Die Frage ist abgelaufen – frag nochmal!", en = "This question expired – ask again!" },
	quiz_reward_balloon = { de = "einen 🎈 Luftballon!", en = "a 🎈 balloon!" },
	quiz_reward_candy = { de = "eine 🍭 Zuckerwatte!", en = "some 🍭 cotton candy!" },
	quiz_reward_coins = { de = "{1} 🪙 Coins!", en = "{1} 🪙 coins!" },
	-- Hausmeister
	janitor_staff = { de = "👷 Hausmeister hier: {1} / {2}", en = "👷 Janitors here: {1} / {2}" },
	janitor_need_more = {
		de = "Dein Park ist gewachsen: {1} von {2} nötigen Hausmeistern. Stell einen weiteren ein, sonst bleibt Müll liegen!",
		en = "Your park has grown: {1} of {2} needed janitors. Hire another one or litter piles up!",
	},
	janitor_enough = { de = "Genug Hausmeister im Park ({1} / {2} nötig).", en = "Enough janitors in the park ({1} / {2} needed)." },
	janitor_hire = { de = "👷 + Hausmeister einstellen (🪙 {1})", en = "👷 + Hire janitor (🪙 {1})" },
	janitor_hut_full = { de = "Häuschen ist voll – baue ein weiteres", en = "Hut is full – build another one" },
	msg_janitor_hired = { de = "👷 Neuer Hausmeister! Jetzt {1} in diesem Häuschen.", en = "👷 New janitor! Now {1} in this hut." },
	msg_janitor_full = { de = "Hier passen keine weiteren Hausmeister rein.", en = "No room for more janitors here." },

	-- Wohlfühl-Fenster
	wb_title = { de = "Wohlfühlen im Park", en = "Park Wellbeing" },
	wb_total = { de = "Gesamt: {1} %", en = "Total: {1} %" },
	wb_deco = { de = "🌷 Deko: {1} / {2} Punkte  (+{3} von {4})", en = "🌷 Decoration: {1} / {2} points  (+{3} of {4})" },
	wb_litter = { de = "Müll: {1} Stück (−{2})", en = "Litter: {1} pieces (−{2})" },
	wb_janitors = { de = "Hausmeister: {1} / {2} nötig", en = "Janitors: {1} / {2} needed" },
	wb_toilets = { de = "Toiletten: {1}", en = "Restrooms: {1}" },
	wb_bins = { de = "Mülleimer: {1}", en = "Trash cans: {1}" },
	wb_tip = {
		de = "Tipp: Bäume, Blumenbeete, Brunnen, Teiche, Bänke und Laternen bringen Deko-Punkte. Großer Park = mehr Deko nötig. Hohes 💚 macht Gäste glücklicher.",
		en = "Tip: trees, flower beds, fountains, ponds, benches and lamps give decoration points. Bigger park = more decoration needed. High 💚 makes guests happier.",
	},
	wb_up = { de = "💚 Wohlfühlen +{1} (jetzt {2} %)", en = "💚 Wellbeing +{1} (now {2} %)" },
	mascot_quiz_hint = { de = "Läuft durch deinen Park – sprich es an für ein Quiz!", en = "Walks through your park – talk to it for a quiz!" },
	msg_quiz_cooldown = { de = "⏳ Nächste Frage in {1} Sek.", en = "⏳ Next question in {1} s" },

	-- Parkwelt & Grundstücke
	tier_S = { de = "Standard-Grundstück", en = "Standard Plot" },
	tier_L = { de = "Großes Grundstück", en = "Large Plot" },
	tier_XL = { de = "Riesen-Grundstück", en = "Huge Plot" },
	tier_short_S = { de = "Standard", en = "Standard" },
	tier_short_L = { de = "Groß", en = "Large" },
	tier_short_XL = { de = "Riesig", en = "Huge" },
	tier_desc_S = { de = "40 × 40 Felder · gratis", en = "40 × 40 tiles · free" },
	tier_desc_L = { de = "L-Form · {1}× so viel Platz", en = "L-shape · {1}× the space" },
	tier_desc_XL = { de = "Riesig mit runden Ecken · {1}× so viel Platz", en = "Huge with round corners · {1}× the space" },
	land_map = { de = "Karte", en = "Map" },
	land_map_title = { de = "🗺️ Parkwelt", en = "🗺️ Park World" },
	land_tour = { de = "Erkundungstour", en = "Explore Tour" },
	land_free = { de = "FREI", en = "FREE" },
	land_yours = { de = "Dein Park", en = "Your park" },
	land_owner = { de = "Park von {1}", en = "{1}'s park" },
	land_go = { de = "🚶 Hingehen", en = "🚶 Go there" },
	land_look = { de = "👀 Anschauen", en = "👀 Look" },
	land_claim = { de = "🏗️ Hier bauen", en = "🏗️ Build here" },
	land_move = { de = "🚚 Hierher umziehen", en = "🚚 Move here" },
	land_buy_coins = { de = "Kaufen: {1} 🪙", en = "Buy: {1} 🪙" },
	land_buy_robux = { de = "Kaufen: {1} R$", en = "Buy: {1} R$" },
	land_owned = { de = "✅ Gekauft", en = "✅ Owned" },
	land_need_buy = { de = "Diese Größe hast du noch nicht. Einmal kaufen – für immer nutzen!", en = "You don't own this size yet. Buy once – use forever!" },
	land_move_info = { de = "Dein ganzer Park zieht mit. Alles bleibt an seinem Platz.", en = "Your whole park moves along. Everything stays in place." },
	land_move_smaller = { de = "Achtung: Das Grundstück ist kleiner. Was nicht passt, kommt ins Lager und kehrt automatisch zurück, sobald wieder Platz ist.", en = "Careful: this plot is smaller. Whatever doesn't fit goes to storage and returns automatically when there is room again." },
	land_quick = { de = "⚡ Nächstes freies Grundstück", en = "⚡ Next free plot" },
	land_welcome_title = { de = "Willkommen in der Parkwelt!", en = "Welcome to the Park World!" },
	land_welcome_text = { de = "Such dir ein Grundstück für deinen Freizeitpark aus. Schau dir alles auf der Karte an, fahr mit dem Tour-Bus oder lauf einfach los – an jedem freien Grundstück steht ein Schild.", en = "Pick a plot for your theme park. Check the map, ride the tour bus or just walk around – every free plot has a sign." },
	land_tour_stop = { de = "Halt: Grundstück {1}", en = "Stop: Plot {1}" },
	land_tour_next = { de = "▶ Weiter", en = "▶ Continue" },
	land_tour_end = { de = "✖ Tour beenden", en = "✖ End tour" },
	land_tour_hint = { de = "Der Bus hält an jedem freien Grundstück.", en = "The bus stops at every free plot." },
	land_storage = { de = "📦 Im Lager: {1} Teile", en = "📦 In storage: {1} items" },
	land_restricted = { de = "Du stehst auf einem größeren Grundstück, bebauen kannst du nur deine Fläche ({1}).", en = "You are on a bigger plot; you can only build on your own area ({1})." },
	msg_plot_claimed = { de = "🎉 Dein {1} gehört dir! Viel Spaß beim Bauen!", en = "🎉 Your {1} is yours! Have fun building!" },
	msg_plot_moved = { de = "🚚 Umzug fertig! Dein Park steht jetzt auf einem {1}.", en = "🚚 Moved! Your park is now on a {1}." },
	msg_plot_taken = { de = "Dieses Grundstück ist schon vergeben.", en = "This plot is already taken." },
	msg_plot_yours = { de = "Das ist schon dein Grundstück.", en = "This is already your plot." },
	msg_no_free_plot = { de = "Gerade ist kein passendes Grundstück frei.", en = "No suitable plot is free right now." },
	msg_move_wait = { de = "⏳ Kurz warten, du bist gerade erst umgezogen.", en = "⏳ Wait a moment, you just moved." },
	msg_tier_bought = { de = "🎉 {1} freigeschaltet – für immer!", en = "🎉 {1} unlocked – forever!" },
	msg_stash_stored = { de = "📦 {1} Teile hatten keinen Platz und liegen im Lager. Sie kommen zurück, sobald du wieder genug Platz hast.", en = "📦 {1} items didn't fit and are in storage. They come back once you have enough room." },
	msg_stash_restored = { de = "📦 {1} Teile aus dem Lager sind wieder aufgebaut!", en = "📦 {1} items from storage are back!" },
	msg_choose_plot = { de = "Such dir zuerst ein Grundstück aus! 🗺️", en = "Pick a plot first! 🗺️" },
	msg_plot_fresh = { de = "🆕 Neues Grundstück ({1})! Dein alter Park ist gespeichert – du kannst ihn über die Karte 🗺️ wieder laden.", en = "🆕 New plot ({1})! Your old park is saved – load it again from the map 🗺️." },
	msg_saved_full = { de = "💾 Speicher voll: Lade oder lösche zuerst einen gespeicherten Park.", en = "💾 Storage full: load or delete a saved park first." },
	msg_saved_loaded = { de = "📥 Alter Park geladen: {1} Teile stehen wieder!", en = "📥 Old park loaded: {1} items are back!" },
	land_ask_title = { de = "Park mitnehmen?", en = "Take your park along?" },
	land_ask_text = { de = "Möchtest du deinen aktuellen Park mit umziehen und auf dem neuen Grundstück aufstellen?", en = "Do you want to move your current park and set it up on the new plot?" },
	land_ask_yes = { de = "Ja, Park mitnehmen", en = "Yes, take my park" },
	land_ask_yes_info = { de = "Alles zieht mit. Das alte Grundstück wird frei.", en = "Everything moves along. The old plot becomes free." },
	land_ask_no = { de = "Nein, neu anfangen", en = "No, start fresh" },
	land_ask_no_info = { de = "Dein Park wird gespeichert. Du kannst ihn später jederzeit wieder laden, wenn genug Platz ist.", en = "Your park gets saved. You can load it again any time later when there is enough room." },
	land_back = { de = "Zurück", en = "Back" },
	land_saved_full = { de = "Du hast schon {1} gespeicherte Parks. Lade oder lösche erst einen, dann kannst du neu anfangen.", en = "You already have {1} saved parks. Load or delete one first to start fresh." },
	land_saved_button = { de = "Gespeicherte Parks ({1})", en = "Saved parks ({1})" },
	land_saved_title = { de = "Gespeicherte Parks", en = "Saved parks" },
	land_saved_empty = { de = "Noch keine gespeicherten Parks.", en = "No saved parks yet." },
	land_saved_need_plot = { de = "Such dir zuerst ein Grundstück aus, dann kannst du einen Park laden.", en = "Pick a plot first, then you can load a park." },
	land_saved_unnamed = { de = "Mein alter Park", en = "My old park" },
	land_saved_info = { de = "{1} · {2} Teile · {3}", en = "{1} · {2} items · {3}" },
	land_saved_load = { de = "Laden", en = "Load" },
	land_saved_space_title = { de = "Nicht genug Platz", en = "Not enough room" },
	land_saved_space = { de = "{1} von {2} Teilen passen gerade nicht auf dein Grundstück. Du kannst trotzdem laden: Der Rest kommt ins Lager und wird automatisch aufgebaut, sobald wieder Platz ist.", en = "{1} of {2} items don't fit on your plot right now. You can still load: the rest goes to storage and is built automatically once there is room." },
	land_saved_force = { de = "📦 Trotzdem laden", en = "📦 Load anyway" },
	land_saved_delete_title = { de = "Park löschen?", en = "Delete park?" },
	land_saved_delete_text = { de = "„{1}“ wird für immer gelöscht. Das kann man nicht rückgängig machen.", en = "\"{1}\" will be deleted forever. This cannot be undone." },
	land_saved_delete_yes = { de = "🗑️ Ja, löschen", en = "🗑️ Yes, delete" },
	car_enter = { de = "Einsteigen", en = "Get in" },
	car_hint = { de = "Fahren: WASD / Pfeile / Joystick. Oder Ziel wählen – das Auto fährt allein.", en = "Drive: WASD / arrows / joystick. Or pick a destination – the car drives itself." },
	car_target = { de = "Ziel wählen", en = "Destination" },
	car_choose_target = { de = "Wohin soll's gehen?", en = "Where to?" },
	car_auto_off = { de = "Selbst fahren", en = "Drive myself" },
	car_exit = { de = "Aussteigen", en = "Get out" },
	car_driving_to = { de = "Autopilot: Fahrt zu Grundstück {1}", en = "Autopilot: driving to plot {1}" },
	car_arrived = { de = "Angekommen bei Grundstück {1}! Steig aus und schau es dir an.", en = "Arrived at plot {1}! Get out and have a look." },
	car_no_road = { de = "Fahr zuerst auf eine Straße, dann klappt der Autopilot.", en = "Drive onto a road first, then the autopilot works." },
	car_no_target = { de = "Dieses Ziel gibt es nicht.", en = "This destination doesn't exist." },
	car_drive_here = { de = "Mit dem Auto hinfahren", en = "Drive there" },
}

function Localization.Get(key, lang, ...)
	local entry = STRINGS[key]
	local text
	if not entry then
		text = key
	else
		text = entry[lang] or entry.de
	end
	local args = { ... }
	for i, value in ipairs(args) do
		text = string.gsub(text, "{" .. i .. "}", function()
			return tostring(value)
		end)
	end
	return text
end

-- 12345 -> "12.345" (de) / "12,345" (en)
function Localization.Number(n, lang)
	n = math.floor(n + 0.5)
	local negative = n < 0
	local s = tostring(math.abs(n))
	local sep = (lang == "en") and "," or "."
	local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse()
	if out:sub(1, 1) == sep then
		out = out:sub(2)
	end
	if negative then
		out = "-" .. out
	end
	return out
end

-- Sekunden -> "1:05:09" bzw. "4:09"
function Localization.Duration(seconds)
	seconds = math.max(0, math.floor(seconds))
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

-- Sekunden -> "45 Sek." / "15 Min." / "2 Std."
function Localization.ShortDuration(seconds, lang)
	if seconds < 60 then
		return seconds .. (lang == "en" and " s" or " Sek.")
	elseif seconds < 3600 then
		return math.floor(seconds / 60 + 0.5) .. (lang == "en" and " min" or " Min.")
	end
	local h = seconds / 3600
	local text = (h == math.floor(h)) and tostring(h) or string.format("%.1f", h)
	return text .. (lang == "en" and " h" or " Std.")
end

return Localization
