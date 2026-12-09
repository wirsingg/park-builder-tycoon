--[[
	Zentrale Sound-Funktionen für Server und Client.

	Audio.PlayAt(key, where)   -> kurzer 3D-Sound an einem Teil/Modell (Server: alle hören ihn)
	Audio.Play2D(key)          -> Sound nur für diesen Spieler (nur Client)
	Audio.Loop(key, where)     -> Dauergeräusch an einem Teil/Modell; gibt das Sound-Objekt zurück
	                              (:Play() / :Stop() oder Audio.SetPlaying(sound, an))

	Die Sounds liegen in drei langen Audio-Dateien ("Sound-Paketen"); jeder Sound ist ein Abschnitt
	darin (PlaybackRegion). Ohne eingetragene Asset-IDs passiert einfach nichts.
]]

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local AssetIds = require(script.Parent.AssetIds)
local SoundConfig = require(script.Parent.SoundConfig)
local SoundSheet = require(script.Parent.SoundSheet)

local Audio = {}

local random = Random.new()

-- Zwei Klanggruppen, damit jeder Spieler Musik bzw. alles leiser/stumm stellen kann
Audio.GROUPS = { "Music", "Rides", "Effects" }

-- Geräusche der Fahrgeschäfte (eigener Regler im Ton-Menü)
local RIDE_KEYS = {
	loop_carousel = true, loop_teacups = true, loop_ferris = true, loop_bumper = true,
	loop_coaster_chain = true, loop_coaster_roll = true, loop_drop_lift = true, loop_lava = true,
	bump = true, drop_release = true,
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
	local entry = SoundSheet[key]
	if not entry then
		return nil, nil
	end
	local assetId = AssetIds.SoundSheets[entry.sheet]
	if type(assetId) ~= "number" or assetId <= 0 then
		return nil, nil
	end
	return "rbxassetid://" .. assetId, entry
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
		local key = sound:GetAttribute("SoundKey")
		local entry = key and SoundSheet[key]
		if entry then
			sound.TimePosition = entry.start
		end
		sound:Play()
	elseif not playing and sound.IsPlaying then
		sound:Stop()
	end
end

return Audio
