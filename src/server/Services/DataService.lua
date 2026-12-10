--[[
	Speichert und lädt Spielerprofile (DataStore).
	- Einfache Sitzungssperre, damit zwei Server dasselbe Profil nicht gleichzeitig überschreiben
	- Autosave alle Config.AUTOSAVE_SECONDS
	- In Studio ohne API-Zugriff: Profile nur im Speicher (Hinweis im Output)
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local DataService = {}

local store = nil
local pendingStore = nil
local ratingStore = nil
DataService.Enabled = false

local profiles = {} -- [player] = data
local SESSION_TIMEOUT = 180
local PROFILE_VERSION = 1

local function defaultProfile(player)
	local lang = "en"
	local ok, locale = pcall(function()
		return player.LocaleId
	end)
	if ok and type(locale) == "string" and string.sub(locale, 1, 2) == "de" then
		lang = "de"
	end
	local items = {}
	local uid = 1
	for _, cell in ipairs(Config.STARTER_PATHS) do
		table.insert(items, { uid = uid, id = "PathPaved", x = cell[1], z = cell[2], r = 0, finishAt = 0 })
		uid = uid + 1
	end
	return {
		version = PROFILE_VERSION,
		coins = Config.START_COINS,
		specialCoins = Config.START_SPECIAL_COINS,
		smileysGood = 0,
		smileysBad = 0,
		reputation = 0,
		levelProgress = 0, -- Coins bis zum nächsten Park-Level aus Einnahmen
		items = items,
		nextUid = uid,
		specials = {}, -- [itemId] = true (Baurecht gekauft)
		specialPlacements = {}, -- [itemId] = Anzahl Platzierungen
		favorites = {},
		settings = { music = 60, rides = 80, effects = 80 }, -- Ton-Lautstärken in Prozent
		unlocked = {}, -- [itemId] = true (Level-Sperre mit Robux übersprungen)
		mascots = {}, -- [mascotId] = true (freigeschaltete Park-Maskottchen)
		kart = { -- Kart-Tuning (gekauft / ausgewählt)
			engine = "E1", tire = "T1", skin = "Red",
			owned = { E1 = true, T1 = true, Red = true, Blue = true },
		},
		activeMascot = "", -- dieses Maskottchen läuft im Park herum ("" = keins)
		boostUntil = 0, -- os.time() bis wann 2x Einnahmen
		lastVipBonus = 0, -- Tag (os.time()//86400) des letzten VIP-Tagesbonus
		parkName = "",
		-- Grundstück: plotTier = Raster, in dem items gespeichert sind ("" = noch keins ausgesucht, wie Standard)
		plotTier = "",
		maxTier = "S", -- größte gekaufte Grundstücksgröße (S, L, XL)
		stash = {}, -- Lager: Bauteile, die beim Umzug keinen Platz hatten (Koordinaten relativ zum Kern)
		lastPlot = 0, -- zuletzt benutztes Grundstück (wird bevorzugt, wenn frei)
		savedParks = {}, -- weggespeicherte Parks { id, name, tier, items, stash, savedAt } (Umzug ohne Mitnehmen)
		nextSavedId = 0,
		lang = lang,
		lastOnline = 0,
		createdAt = os.time(),
		stats = { guests = 0, earned = 0 },
		receipts = {},
		tutorialDone = false,
	}
end

-- Fehlende Felder bei älteren Profilen ergänzen
local function reconcile(data, player)
	-- Spielstände von vor der Parkwelt: Park stand auf einem Standard-Grundstück
	if data.plotTier == nil then
		data.plotTier = "S"
	end
	local template = defaultProfile(player)
	for key, value in pairs(template) do
		if data[key] == nil then
			data[key] = value
		end
	end
	return data
end

function DataService.Init()
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(Config.DATASTORE_NAME)
		pendingStore = DataStoreService:GetDataStore(Config.PENDING_STORE_NAME)
		ratingStore = DataStoreService:GetOrderedDataStore(Config.RATING_STORE_NAME)
		-- Testaufruf: schlägt in Studio ohne API-Zugriff fehl
		store:GetAsync("__probe")
	end)
	DataService.Enabled = ok
	if not ok then
		warn("[DataService] DataStore nicht verfügbar, Profile werden NICHT gespeichert:", err)
		if RunService:IsStudio() then
			warn("[DataService] In Studio: Game Settings > Security > 'Enable Studio Access to API Services' einschalten.")
		end
	end
end

local function key(userId)
	return "Player_" .. tostring(userId)
end

-- Profil laden (mit Sitzungssperre). Gibt nil zurück, wenn Laden fehlschlägt.
function DataService.Load(player)
	if not DataService.Enabled then
		local data = defaultProfile(player)
		profiles[player] = data
		return data, true
	end
	local result = nil
	for attempt = 1, 5 do
		local ok, err = pcall(function()
			store:UpdateAsync(key(player.UserId), function(old)
				local now = os.time()
				if old and old.session and old.session.job ~= game.JobId and now - (old.session.time or 0) < SESSION_TIMEOUT then
					-- Profil ist noch in einem anderen Server aktiv: nicht anfassen
					result = "locked"
					return nil
				end
				local data = old or defaultProfile(player)
				data = reconcile(data, player)
				data.session = { job = game.JobId, time = now }
				result = data
				return data
			end)
		end)
		if ok and type(result) == "table" then
			profiles[player] = result
			return result, false
		end
		if not ok then
			warn("[DataService] Laden fehlgeschlagen (Versuch " .. attempt .. "):", err)
		end
		if not player.Parent then
			return nil
		end
		task.wait(attempt == 1 and 3 or 6)
	end
	-- Sperre nach mehreren Versuchen übernehmen (alter Server ist vermutlich abgestürzt)
	local ok = pcall(function()
		store:UpdateAsync(key(player.UserId), function(old)
			local data = reconcile(old or defaultProfile(player), player)
			data.session = { job = game.JobId, time = os.time() }
			result = data
			return data
		end)
	end)
	if ok and type(result) == "table" then
		profiles[player] = result
		return result, false
	end
	return nil
end

function DataService.Get(player)
	return profiles[player]
end

function DataService.Save(player, release)
	local data = profiles[player]
	if not data then
		return false
	end
	if player.Parent then
		data.lastOnline = os.time()
	end
	if not DataService.Enabled then
		return true
	end
	local ok, err = pcall(function()
		store:UpdateAsync(key(player.UserId), function(old)
			if old and old.session and old.session.job ~= game.JobId then
				-- Jemand anderes hat das Profil übernommen: nicht überschreiben
				return nil
			end
			data.session = (not release) and { job = game.JobId, time = os.time() } or nil
			return data
		end)
	end)
	if not ok then
		warn("[DataService] Speichern fehlgeschlagen:", err)
	end
	return ok
end

function DataService.Release(player)
	DataService.Save(player, true)
	profiles[player] = nil
end

-- Profil eines anderen Spielers nur lesen (für Besuchskopien)
function DataService.ReadOnly(userId)
	if not DataService.Enabled then
		return nil
	end
	local ok, data = pcall(function()
		return store:GetAsync(key(userId))
	end)
	if ok then
		return data
	end
	return nil
end

-- Ticket-Coins für abwesende Parkbesitzer gutschreiben
function DataService.AddPending(userId, amount)
	if not DataService.Enabled or amount <= 0 then
		return
	end
	pcall(function()
		pendingStore:UpdateAsync(tostring(userId), function(old)
			return (tonumber(old) or 0) + amount
		end)
	end)
end

-- Offene Gutschriften abholen (setzt sie auf 0)
function DataService.ClaimPending(userId)
	if not DataService.Enabled then
		return 0
	end
	local claimed = 0
	local ok = pcall(function()
		pendingStore:UpdateAsync(tostring(userId), function(old)
			claimed = tonumber(old) or 0
			if claimed <= 0 then
				return nil
			end
			return 0
		end)
	end)
	if not ok then
		return 0
	end
	return claimed
end

-- Bewertung für "Zufälliger Park" veröffentlichen
function DataService.PublishRating(userId, rating)
	if not DataService.Enabled then
		return
	end
	pcall(function()
		ratingStore:SetAsync(tostring(userId), math.floor(rating))
	end)
end

function DataService.TopParks(count)
	if not DataService.Enabled then
		return {}
	end
	local list = {}
	pcall(function()
		local pages = ratingStore:GetSortedAsync(false, count or 50)
		for _, entry in ipairs(pages:GetCurrentPage()) do
			table.insert(list, tonumber(entry.key))
		end
	end)
	return list
end

function DataService.NewUid(data)
	local uid = data.nextUid
	data.nextUid = uid + 1
	return uid
end

function DataService.Start()
	task.spawn(function()
		while true do
			task.wait(Config.AUTOSAVE_SECONDS)
			for player in pairs(profiles) do
				task.spawn(DataService.Save, player, false)
			end
		end
	end)
	game:BindToClose(function()
		local threads = 0
		for player in pairs(profiles) do
			threads = threads + 1
			task.spawn(function()
				DataService.Save(player, true)
				threads = threads - 1
			end)
		end
		local start = os.clock()
		while threads > 0 and os.clock() - start < 25 do
			task.wait(0.2)
		end
	end)
end

DataService.GenerateId = function()
	return HttpService:GenerateGUID(false)
end

return DataService
