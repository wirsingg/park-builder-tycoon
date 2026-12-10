--[[
	Zentrale Sound-Funktionen für Server und Client.

	Audio.PlayAt(key, where)   -> kurzer 3D-Sound an einem Teil/Modell (Server: alle hören ihn)
	Audio.Play2D(key)          -> Sound nur für diesen Spieler (nur Client)
	Audio.Loop(key, where)     -> Dauergeräusch an einem Teil/Modell; gibt das Sound-Objekt zurück
	                              (:Play() / :Stop() oder Audio.SetPlaying(sound, an))

	Klangkonzept (Version 2): alle Melodien und Glocken in C-Dur, Tempo 66/132, gleiche Lautheit je
	Kategorie, ein gemeinsamer kleiner Raumhall. Dazu: gleiche Sounds werden begrenzt (kein Klang-Brei),
	Level-Up/Kauf machen die Musik kurz leiser, vor einem Fahrgeschäft mit Melodie wird die Parkmusik leiser.

	Die Sounds liegen in drei langen Audio-Dateien ("Sound-Paketen"); jeder Sound ist ein Abschnitt
	darin (PlaybackRegion). Ohne eingetragene Asset-IDs passiert einfach nichts.
]]

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local AssetIds = require(script.Parent.AssetIds)
local SoundConfig = require(script.Parent.SoundConfig)
local SoundSheet = require(script.Parent.SoundSheet)
local SoundSheetV1 = require(script.Parent.SoundSheetV1)

local Audio = {}

local random = Random.new()

-- Zwei Klanggruppen, damit jeder Spieler Musik bzw. alles leiser/stumm stellen kann
Audio.GROUPS = { "Music", "Rides", "Effects" }

-- Geräusche der Fahrgeschäfte (eigener Regler im Ton-Menü)
local RIDE_KEYS = {
	loop_carousel = true, loop_teacups = true, loop_ferris = true, loop_bumper = true,
	loop_coaster_chain = true, loop_coaster_roll = true, loop_drop_lift = true, loop_lava = true,
	bump = true, drop_release = true, engine_kart = true,
}

function Audio.InitGroups()
	for _, name in ipairs(Audio.GROUPS) do
		if not SoundService:FindFirstChild(name) then
			local g = Instance.new("SoundGroup")
			g.Name = name
			g.Volume = 1
			g.Parent = SoundService
		end
	end
end

function Audio.GroupFor(key)
	local name = "Effects"
	if key == "music_park" or key == "music_calm" then
		name = "Music"
	elseif string.sub(key, 1, 6) == "music_" or string.sub(key, 1, 5) == "ride_" or string.sub(key, 1, 7) == "scream_" or RIDE_KEYS[key] then
		name = "Rides"
	end
	return SoundService:FindFirstChild(name)
end

local function soundId(key)
	local override = SoundConfig.Override[key]
	if type(override) == "string" and override ~= "" and override ~= "rbxassetid://0" then
		return override, nil
	end
	-- neue Pakete (Version 2), sonst die alten, solange die neuen noch nicht hochgeladen sind
	for _, sheet in ipairs({ SoundSheet, SoundSheetV1 }) do
		local entry = sheet[key]
		local assetId = entry and AssetIds.SoundSheets[entry.sheet]
		if type(assetId) == "number" and assetId > 0 then
			return "rbxassetid://" .. assetId, entry
		end
	end
	return nil, nil
end

-- Derselbe kurze Sound höchstens einmal pro 0.07 s und höchstens 4-mal gleichzeitig -> kein Klang-Brei
local MIN_GAP = 0.07
local MAX_VOICES = 4
local lastStart = {}
local voices = {}

local function allowVoice(key, length)
	local now = os.clock()
	if lastStart[key] and now - lastStart[key] < MIN_GAP then
		return false
	end
	if (voices[key] or 0) >= MAX_VOICES then
		return false
	end
	lastStart[key] = now
	voices[key] = (voices[key] or 0) + 1
	task.delay(length, function()
		voices[key] = math.max(0, (voices[key] or 1) - 1)
	end)
	return true
end

-- Ducking: Hintergrundmusik kurz leiser, wenn etwas Wichtiges passiert (Level-Up, Kauf ...)
local DUCK_KEYS = { level_up = 0.35, purchase = 0.45, unlock = 0.45, build_done = 0.7, coins_many = 0.7, special_coin = 0.7 }
local duckables = setmetatable({}, { __mode = "k" })
local duckUntil = 0

function Audio.RegisterDuckable(sound)
	if sound then
		duckables[sound] = sound.Volume
	end
end

function Audio.SetDuckBase(sound, volume)
	if sound and duckables[sound] then
		duckables[sound] = volume
		if os.clock() >= duckUntil then
			game:GetService("TweenService"):Create(sound, TweenInfo.new(1.5), { Volume = volume }):Play()
		end
	end
end

local duckToken = 0
function Audio.Duck(factor, seconds)
	local TweenService = game:GetService("TweenService")
	duckToken += 1
	local token = duckToken
	duckUntil = os.clock() + seconds
	for s, base in pairs(duckables) do
		if s.Parent then
			TweenService:Create(s, TweenInfo.new(0.25), { Volume = base * factor }):Play()
		end
	end
	task.delay(seconds, function()
		if token ~= duckToken then
			return -- ein späteres Ducking läuft noch
		end
		for s, base in pairs(duckables) do
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(1.2), { Volume = base }):Play()
			end
		end
	end)
end

function Audio.Available(key)
	return soundId(key) ~= nil
end

-- Erzeugt ein fertig eingestelltes Sound-Objekt (oder nil, wenn kein Audio vorhanden ist)
function Audio.Make(key, looped)
	local id, entry = soundId(key)
	if not id then
		return nil
	end
	local cfg = SoundConfig.Sounds[key] or {}
	local s = Instance.new("Sound")
	s.Name = "Sfx_" .. key
	s.SoundId = id
	s.Volume = cfg.volume or 0.5
	if cfg.pitch and cfg.pitch > 0 then
		s.PlaybackSpeed = 1 + random:NextNumber(-cfg.pitch, cfg.pitch)
	end
	if cfg.min then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = cfg.min
		s.RollOffMaxDistance = cfg.max or cfg.min * 8
	end
	local isLoop = looped
	if isLoop == nil then
		isLoop = entry ~= nil and entry.loop == true
	end
	s.Looped = isLoop
	if entry then
		s.PlaybackRegionsEnabled = true
		local stop = entry.start + entry.length
		s.PlaybackRegion = NumberRange.new(entry.start, stop)
		if isLoop then
			s.LoopRegion = NumberRange.new(entry.start, stop)
		end
		s.TimePosition = entry.start
	end
	s.SoundGroup = Audio.GroupFor(key)
	s:SetAttribute("SoundKey", key)
	if entry then
		s:SetAttribute("RegionStart", entry.start)
	end
	if string.sub(key, 1, 6) == "music_" and key ~= "music_park" and key ~= "music_calm" then
		-- Fahrgeschäft-Melodie: der Client macht die Parkmusik leiser, wenn man davorsteht
		game:GetService("CollectionService"):AddTag(s, "RideMusic")
	end
	return s, entry
end

local function anchorPart(where)
	if typeof(where) ~= "Instance" then
		return nil
	end
	if where:IsA("BasePart") or where:IsA("Attachment") then
		return where
	end
	if where:IsA("Model") then
		return where.PrimaryPart or where:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

-- Kurzer Sound an einer Stelle (Teil, Modell oder Vector3)
function Audio.PlayAt(key, where, volumeScale)
	local s, entry = Audio.Make(key, false)
	if not s then
		return nil
	end
	if not allowVoice(key, (entry and entry.length) or 1) then
		s:Destroy()
		return nil
	end
	if volumeScale then
		s.Volume = s.Volume * volumeScale
	end
	local parent = anchorPart(where)
	local temp
	if not parent and typeof(where) == "Vector3" then
		temp = Instance.new("Part")
		temp.Name = "SoundAnchor"
		temp.Anchored = true
		temp.CanCollide = false
		temp.CanQuery = false
		temp.CanTouch = false
		temp.Transparency = 1
		temp.Size = Vector3.new(0.2, 0.2, 0.2)
		temp.Position = where
		temp.Parent = workspace
		parent = temp
	end
	if not parent then
		s:Destroy()
		return nil -- kein Ort -> lieber still als für alle überall hörbar
	end
	s.Parent = parent
	s:Play()
	local life = ((entry and entry.length) or 6) / math.max(s.PlaybackSpeed, 0.1) + 0.5
	Debris:AddItem(s, life)
	if temp then
		Debris:AddItem(temp, life)
	end
	return s
end

-- Sound nur für den lokalen Spieler (Client)
function Audio.Play2D(key, volumeScale)
	if not RunService:IsClient() then
		return nil
	end
	local s, entry = Audio.Make(key, false)
	if not s then
		return nil
	end
	if not allowVoice(key, (entry and entry.length) or 1) then
		s:Destroy()
		return nil
	end
	if DUCK_KEYS[key] then
		Audio.Duck(DUCK_KEYS[key], math.min((entry and entry.length) or 2, 3))
	end
	s.RollOffMode = Enum.RollOffMode.Inverse
	if volumeScale then
		s.Volume = s.Volume * volumeScale
	end
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, ((entry and entry.length) or 6) / math.max(s.PlaybackSpeed, 0.1) + 0.5)
	return s
end

-- Dauergeräusch an einem Objekt (spielt noch nicht)
function Audio.Loop(key, where)
	local s = Audio.Make(key, true)
	if not s then
		return nil
	end
	s.Parent = anchorPart(where) or SoundService
	return s
end

-- Loop sanft ein-/ausschalten
function Audio.SetPlaying(sound, playing)
	if not sound then
		return
	end
	if playing and not sound.IsPlaying then
		local start = sound:GetAttribute("RegionStart")
		if start then
			sound.TimePosition = start
		end
		sound:Play()
	elseif not playing and sound.IsPlaying then
		sound:Stop()
	end
end

return Audio
