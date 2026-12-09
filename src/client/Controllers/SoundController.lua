--[[
	Client-Sounds: Knopf-Klicks, Münzen, Level-Aufstieg, Robux-Käufe, Parkmusik und Menschenmenge.
	Die Geräusche in der Welt (Fahrgeschäfte, Stände, Bauen ...) startet der Server (Audio.PlayAt / Audio.Loop).

	🔊-Knopf öffnet das Ton-Menü: Hintergrundmusik, Fahrgeschäfte und Effekte getrennt regelbar
	(0-100 %, wird im Spielstand gespeichert).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local SoundConfig = require(Shared.SoundConfig)
local Remotes = require(Shared.Remotes)

local State = require(script.Parent.State)

local SoundController = {}

local player = Players.LocalPlayer
local volumes = { music = 60, rides = 80, effects = 80 } -- Prozent
local loadedFromSave = false
local saveToken = 0
local GROUP_OF = { music = "Music", rides = "Rides", effects = "Effects" }
local music, crowd
local lastCoinSound = 0
local last = nil

local function group(name)
	return SoundService:FindFirstChild(name)
end

-- 80 % = normale Lautstärke, 100 % = etwas lauter
local function applyVolumes()
	for kind, name in pairs(GROUP_OF) do
		local g = group(name)
		if g then
			g.Volume = (volumes[kind] or 80) / 80
		end
	end
end

function SoundController.Icon()
	local total = volumes.music + volumes.rides + volumes.effects
	if total == 0 then
		return "🔇"
	elseif total < 120 then
		return "🔉"
	end
	return "🔊"
end

function SoundController.GetVolume(kind)
	return volumes[kind] or 0
end

-- Lautstärke ändern und (kurz verzögert) speichern
function SoundController.SetVolume(kind, pct)
	if not GROUP_OF[kind] then
		return
	end
	volumes[kind] = math.clamp(math.floor(pct + 0.5), 0, 100)
	applyVolumes()
	saveToken = saveToken + 1
	local token = saveToken
	task.delay(1.5, function()
		if token == saveToken then
			pcall(function()
				Remotes.Get("SaveSettings"):InvokeServer(volumes)
			end)
		end
	end)
end

function SoundController.Play(key, volumeScale)
	return Audio.Play2D(key, volumeScale)
end

-- Jeder Knopf im Spiel klickt (auch später erzeugte)
local function hookButton(b)
	if b:IsA("GuiButton") and not b:GetAttribute("SilentClick") then
		b.Activated:Connect(function()
			Audio.Play2D("ui_click")
		end)
	end
end

local function hookGui(gui)
	for _, d in ipairs(gui:GetDescendants()) do
		hookButton(d)
	end
	gui.DescendantAdded:Connect(hookButton)
end

-- Münzen, Special Coins, Level: Unterschiede zwischen zwei Zustands-Updates hörbar machen
local function onState()
	local d = State.data
	-- gespeicherte Lautstärken einmal übernehmen
	if not loadedFromSave and type(d.settings) == "table" then
		loadedFromSave = true
		for kind in pairs(GROUP_OF) do
			if type(d.settings[kind]) == "number" then
				volumes[kind] = d.settings[kind]
			end
		end
		applyVolumes()
	end
	if not last then
		last = { coins = d.coins, specialCoins = d.specialCoins, reputation = d.reputation }
		return
	end
	local now = os.clock()
	local gained = (d.coins or 0) - (last.coins or 0)
	if gained > 0 and now - lastCoinSound > 0.18 then
		lastCoinSound = now
		Audio.Play2D(gained >= 500 and "coins_many" or "coin")
	end
	if (d.specialCoins or 0) > (last.specialCoins or 0) then
		Audio.Play2D("special_coin")
	end
	if (d.reputation or 0) > (last.reputation or 0) then
		Audio.Play2D("level_up")
	end
	last.coins, last.specialCoins, last.reputation = d.coins, d.specialCoins, d.reputation
	-- Menschenmenge: lauter, je mehr Gäste im Park sind
	if crowd then
		local guests = d.guests or 0
		crowd.Volume = SoundConfig.CROWD_MAX_VOLUME * math.clamp(guests / SoundConfig.CROWD_FULL_GUESTS, 0, 1)
	end
end

function SoundController.Init()
	-- Klanggruppen kommen vom Server
	SoundService:WaitForChild("Music", 10)
	SoundService:WaitForChild("Effects", 10)
	SoundService:WaitForChild("Rides", 10)
	applyVolumes()

	local playerGui = player:WaitForChild("PlayerGui")
	for _, gui in ipairs(playerGui:GetChildren()) do
		hookGui(gui)
	end
	playerGui.ChildAdded:Connect(hookGui)

	State.Changed:Connect(onState)

	-- Robux-Käufe: Kassenklingeln
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _, isPurchased)
		if userId == player.UserId and isPurchased then
			Audio.Play2D("purchase")
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, _, isPurchased)
		if who == player and isPurchased then
			Audio.Play2D("purchase")
		end
	end)

	-- Hintergrund: Parkmusik + Menschenmenge (beide 2D, nur für diesen Spieler)
	-- ruhige Musik (Paket "Ambient"), solange die nicht hochgeladen ist: alte Parkmusik
	music = Audio.Make("music_calm", true) or Audio.Make("music_park", true)
	if music then
		music.Parent = SoundService
		music:Play()
		Audio.RegisterDuckable(music)
		-- Vor einem Fahrgeschäft mit eigener Melodie: Parkmusik leiser, damit sich nichts überlagert
		local base = music.Volume
		local CollectionService = game:GetService("CollectionService")
		task.spawn(function()
			local near = false
			while music.Parent do
				task.wait(0.5)
				local cam = workspace.CurrentCamera
				local isNear = false
				if cam then
					for _, s in ipairs(CollectionService:GetTagged("RideMusic")) do
						local p = s.Parent
						if s.IsPlaying and p and p:IsA("BasePart") then
							if (p.Position - cam.Focus.Position).Magnitude < s.RollOffMaxDistance * 0.6 then
								isNear = true
								break
							end
						end
					end
				end
				if isNear ~= near then
					near = isNear
					Audio.SetDuckBase(music, near and base * 0.3 or base)
				end
			end
		end)
	end
	crowd = Audio.Make("loop_crowd", true)
	if crowd then
		crowd.Volume = 0
		crowd.Parent = SoundService
		crowd:Play()
	end
end

return SoundController
