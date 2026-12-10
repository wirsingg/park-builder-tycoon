--[[
	Client-Zustand: Coins, Ruf, Sprache usw. vom Server.
	State.Changed feuert bei jeder Aktualisierung.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)

local State = {}

local changed = Instance.new("BindableEvent")
State.Changed = changed.Event

State.data = {
	coins = 0,
	specialCoins = 0,
	smileysGood = 0,
	smileysBad = 0,
	reputation = 0,
	lang = "de",
	plotIndex = 0,
	specials = {},
	specialPlacements = {},
	favorites = {},
	rating = 0,
	guests = 0,
	hasVault = false,
	passes = {},
	wellbeing = 100,
	litter = 0,
	boostUntil = 0,
	unlocked = {},
	mascots = {},
	activeMascot = "",
	savingEnabled = true,
	kart = { engine = "E1", tire = "T1", skin = "Red", owned = {} },
}

-- Item trotz zu niedrigem Park-Level per Robux freigeschaltet?
function State.LevelOk(itemId, def)
	return State.data.reputation >= def.rep or (State.data.unlocked or {})[itemId] == true
end

function State.BoostLeft()
	return math.max(0, (State.data.boostUntil or 0) - workspace:GetServerTimeNow())
end

local function apply(newState)
	if type(newState) ~= "table" then
		return
	end
	local oldLang = State.data.lang
	for k, v in pairs(newState) do
		State.data[k] = v
	end
	changed:Fire(oldLang ~= State.data.lang)
end

function State.Init()
	Remotes.Get("State").OnClientEvent:Connect(apply)
	task.spawn(function()
		local ok, result = pcall(function()
			return Remotes.Get("GetState"):InvokeServer()
		end)
		if ok then
			apply(result)
		end
	end)
end

function State.T(key, ...)
	return Localization.Get(key, State.data.lang, ...)
end

function State.Num(n)
	return Localization.Number(n, State.data.lang)
end

function State.Lang()
	return State.data.lang
end

function State.MyPlot()
	local index = State.data.plotIndex
	if not index or index == 0 then
		return nil
	end
	local plots = workspace:FindFirstChild("Plots")
	return plots and plots:FindFirstChild("Plot" .. index)
end

function State.IsFavorite(userId)
	for _, id in ipairs(State.data.favorites or {}) do
		if id == userId then
			return true
		end
	end
	return false
end

State.LocalPlayer = Players.LocalPlayer

return State
