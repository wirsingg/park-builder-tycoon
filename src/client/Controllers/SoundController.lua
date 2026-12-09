--[[
	Client-Sounds: Knopf-Klicks, Münzen, Level-Aufstieg, Robux-Käufe, Parkmusik und Menschenmenge.
	Die Geräusche in der Welt (Fahrgeschäfte, Stände, Bauen ...) startet der Server (Audio.PlayAt / Audio.Loop).

	🔊-Knopf: Alles an -> Musik aus -> Alles aus (wird pro Gerät gemerkt, solange das Spiel läuft).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local SoundConfig = require(Shared.SoundConfig)

local State = require(script.Parent.State)

local SoundController = {}

local player = Players.LocalPlayer
local mode = 1 -- 1 = alles an, 2 = Musik aus, 3 = alles aus
local MODE_ICONS = { "🔊", "🔉", "🔇" }
local music, crowd
local lastCoinSound = 0
local last = nil

local function group(name)
	return SoundService:FindFirstChild(name)
end

local function applyMode()
	local m = group("Music")
	local e = group("Effects")
	if m then
		m.Volume = (mode == 1) and 1 or 0
	end
	if e then
		e.Volume = (mode == 3) and 0 or 1
	end
	player:SetAttribute("SoundMode", mode)
end

function SoundController.Icon()
	return MODE_ICONS[mode]
end

function SoundController.CycleMode()
	mode = (mode % 3) + 1
	applyMode()
	return MODE_ICONS[mode]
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
	applyMode()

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
	end
	crowd = Audio.Make("loop_crowd", true)
	if crowd then
		crowd.Volume = 0
		crowd.Parent = SoundService
		crowd:Play()
	end
end

return SoundController
