--[[
	Zweisprachige Texte (Deutsch / Englisch).
	Platzhalter {1}, {2} ... werden durch Argumente ersetzt.
]]

local Localization = {}

local STRINGS = {
	-- HUD
	coins = { de = "Coins", en = "Coins" },
	reputation = { de = "Ruf", en = "Rep" },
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
	cat_stall = { de = "Stände", en = "Stalls" },
	cat_ride = { de = "Fahrgeschäfte", en = "Rides" },

	-- Bauen
	rotate = { de = "Drehen", en = "Rotate" },
	place = { de = "Platzieren", en = "Place" },
	done = { de = "Fertig", en = "Done" },
	demolish = { de = "Abreißen", en = "Demolish" },
	build_hint_pc = {
		de = "Klicken = platzieren · R = drehen · Q = beenden",
		en = "Click = place · R = rotate · Q = exit",
	},
	build_hint_touch = {
		de = "Tippen oder Objekt ziehen · ⟲ ⟳ drehen · ✔ platzieren",
		en = "Tap or drag the object · ⟲ ⟳ rotate · ✔ place",
	},
	demolish_hint = {
		de = "Tippe ein Bauteil an, um es abzureißen ({1} % zurück)",
		en = "Tap an item to demolish it ({1} % refund)",
	},
	needs_rep = { de = "Ruf {1} nötig", en = "Needs {1} rep" },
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
	ticket_price = { de = "Ticketpreis für Besucher", en = "Ticket price for visitors" },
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
	paid_ticket = { de = "Ticket bezahlt: {1} Coins", en = "Ticket paid: {1} coins" },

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
	stall_prompt_paid = { de = "Kaufen ({1} Coins)", en = "Buy ({1} coins)" },
	msg_bought_food = { de = "Guten Appetit! Klicke zum Essen.", en = "Enjoy! Click to eat." },
	msg_hands_full = { de = "Du hast schon genug in der Hand.", en = "Your hands are full." },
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
	msg_needs_rep = { de = "Dafür brauchst du {1} Ruf.", en = "You need {1} reputation." },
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
	msg_rep_up = { de = "+{1} Ruf", en = "+{1} rep" },
	msg_need_path = {
		de = "Tipp: Verbinde Attraktionen mit Wegen, damit Gäste sie erreichen.",
		en = "Tip: Connect attractions with paths so guests can reach them.",
	},
	msg_saved_off = {
		de = "Speichern ist in Studio aus. Aktiviere 'Studio Access to API Services'.",
		en = "Saving is off in Studio. Enable 'Studio Access to API Services'.",
	},
	msg_cannot_remove = { de = "Das kann nicht abgerissen werden.", en = "This cannot be removed." },

	-- Offline
	offline_title = { de = "Willkommen zurück!", en = "Welcome back!" },
	offline_body = {
		de = "Während du weg warst ({1}), haben Gäste {2} Coins und {3} Ruf gebracht.",
		en = "While you were away ({1}), guests brought {2} coins and {3} rep.",
	},
	offline_cap = { de = "Maximal {1} Std. werden angerechnet.", en = "Up to {1} h are counted." },
	offline_vault = { de = "Offline-Tresor (24 Std.)", en = "Offline Vault (24 h)" },
	collect = { de = "Einsammeln", en = "Collect" },

	welcome = {
		de = "Willkommen in deinem Park! Tippe auf 'Bauen' und starte mit einem Kinderkarussell.",
		en = "Welcome to your park! Tap 'Build' and start with a Kiddie Carousel.",
	},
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
