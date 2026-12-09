--[[
	Park-Maskottchen
	- Drei Maskottchen (Sunny, Bruno, Cloudy): freischalten mit Park-Level + Coins oder direkt mit Robux.
	- Das ausgewählte Maskottchen hüpft im Park des Besitzers über die Wege und winkt.
	- Gäste in der Nähe werden fröhlicher.
	- Spieler können es ansprechen und bekommen ein kleines Quiz (Grundschule, 4. Klasse):
	  Rechenaufgabe oder Lückensatz mit 4 Antworten. Richtig = Luftballon, Zuckerwatte oder Coins.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local GridUtil = require(Shared.GridUtil)
local ModelFactory = require(Shared.ModelFactory)
local Quiz = require(Shared.Quiz)

local MascotService = {}

local Services
local active = {} -- [plot] = { id, model, token, limbs, cell, pauseUntil, facing }
local quizzes = {} -- [player] = { correct, answerText, expires }
local cooldownUntil = {} -- [player] = os.clock()

local WALK_SPEED = 5 -- Studs pro Sekunde
local HOP_HEIGHT = 0.45
local FPS = 1 / 30
local LIMBS = { "Torso", "Head", "ArmL", "ArmR", "LegL", "LegR" }

local function isMascot(id)
	local def = type(id) == "string" and Catalog.Get(id)
	return def ~= nil and def ~= false and def.category == "mascot"
end

local function cellCFrame(plot, key)
	local x, z = GridUtil.KeyToCell(key)
	return plot.cframe * CFrame.new(GridUtil.CellCenter(x, z))
end

-- Pose setzen: ganzes Modell + Gelenke drehen (swing = Beine/Arme, wave = rechter Arm winkt)
local function pose(state, cf, swing, wave)
	local model = state.model
	if not model.Parent then
		return
	end
	model:PivotTo(cf)
	for name, rest in pairs(state.limbs) do
		local limb = model:FindFirstChild(name)
		if limb then
			local rot = CFrame.new()
			if name == "LegL" or name == "ArmR" then
				rot = CFrame.Angles(swing, 0, 0)
			elseif name == "LegR" or name == "ArmL" then
				rot = CFrame.Angles(-swing, 0, 0)
			elseif name == "Head" then
				rot = CFrame.Angles(0, 0, swing * 0.15)
			end
			if name == "ArmR" and wave ~= 0 then
				rot = CFrame.Angles(0, 0, math.rad(150) + wave)
			end
			limb:PivotTo(cf * rest * rot)
		end
	end
end

local function facing(from, to)
	local flat = Vector3.new(to.X, from.Y, to.Z)
	if (flat - from).Magnitude < 0.01 then
		return nil
	end
	return CFrame.lookAt(from, flat)
end

local function idle(state, seconds, doWave)
	local t = 0
	local base = state.cf
	while t < seconds and state.running do
		local wave = doWave and (math.sin(t * 8) * 0.35 + 0.01) or 0
		pose(state, base * CFrame.new(0, math.abs(math.sin(t * 2)) * 0.1, 0), 0, doWave and wave or 0)
		t = t + task.wait(FPS)
	end
end

local function walkTo(state, targetCF)
	local startPos = state.cf.Position
	local endPos = targetCF.Position
	local dist = (endPos - startPos).Magnitude
	if dist < 0.05 then
		return
	end
	local look = facing(startPos, endPos) or state.cf
	local rotation = look - look.Position
	local t = 0
	local duration = dist / WALK_SPEED
	while t < duration and state.running do
		-- Pause, wenn gerade jemand mit dem Maskottchen spricht
		if os.clock() < state.pauseUntil then
			local who = state.lookAt
			if who then
				local turned = facing(state.cf.Position, who)
				if turned then
					state.cf = turned
				end
			end
			idle(state, math.min(0.5, state.pauseUntil - os.clock()), true)
			state.cf = CFrame.new(state.cf.Position) * rotation
		else
			local alpha = t / duration
			local pos = startPos:Lerp(endPos, alpha)
			local phase = t * math.pi * 2 * 1.6
			state.cf = CFrame.new(pos) * rotation
			pose(state, state.cf * CFrame.new(0, math.abs(math.sin(phase)) * HOP_HEIGHT, 0), math.sin(phase) * 0.6, 0)
			t = t + task.wait(FPS)
		end
	end
	state.cf = CFrame.new(endPos) * rotation
end

local function pathKeys(plot)
	local keys = {}
	for key in pairs(plot.paths or {}) do
		table.insert(keys, key)
	end
	return keys
end

local function walkLoop(plot, state)
	local entry = Services.PlotService.EntryKeys(plot)
	state.cell = entry[math.random(1, #entry)]
	state.cf = cellCFrame(plot, state.cell)
	pose(state, state.cf, 0, 0)
	local lastCheer = 0
	while state.running do
		local keys = pathKeys(plot)
		local target = (#keys > 0) and keys[math.random(1, #keys)] or state.cell
		local path = Services.PlotService.FindPath(plot, state.cell, { target })
		if not path or #path < 2 then
			-- Weg weg (abgerissen)? Zurück zum Eingang springen
			if not plot.paths[state.cell] then
				state.cell = entry[1]
				state.cf = cellCFrame(plot, state.cell)
			end
			idle(state, 2.5, true)
		else
			for i = 2, math.min(#path, 14) do
				if not state.running or not plot.paths[path[i]] then
					break
				end
				walkTo(state, cellCFrame(plot, path[i]))
				state.cell = path[i]
				if os.clock() - lastCheer > 2 then
					lastCheer = os.clock()
					Services.GuestService.Cheer(plot, state.cf.Position, Config.MASCOT_CHEER_RADIUS, Config.MASCOT_CHEER_AMOUNT)
				end
			end
			idle(state, 1.5 + math.random() * 2, math.random() < 0.6)
		end
	end
end

---------------------------------------------------------------------------
-- Quiz
---------------------------------------------------------------------------
local function startQuiz(player, plot, state)
	local now = os.clock()
	if quizzes[player] and quizzes[player].expires > now then
		return
	end
	local wait = (cooldownUntil[player] or 0) - now
	if wait > 0 then
		Services.EconomyService.Notify(player, "msg_quiz_cooldown", math.ceil(wait))
		return
	end
	local data = Services.DataService.Get(player)
	local lang = data and data.lang or "de"
	local q = Quiz.Generate(lang)
	quizzes[player] = { correct = q.correct, answerText = q.choices[q.correct], expires = now + 90 }
	state.pauseUntil = now + 8
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	state.lookAt = root and root.Position or nil
	Remotes.Get("Quiz"):FireClient(player, {
		mascot = state.id,
		kind = q.kind,
		question = q.question,
		choices = q.choices,
	})
end

local function answerQuiz(player, choice)
	local q = quizzes[player]
	if not q or type(choice) ~= "number" then
		return nil
	end
	quizzes[player] = nil
	if os.clock() > q.expires then
		return nil
	end
	if choice ~= q.correct then
		cooldownUntil[player] = os.clock() + Config.QUIZ_WRONG_COOLDOWN
		return { correct = false, answer = q.answerText }
	end
	cooldownUntil[player] = os.clock() + Config.QUIZ_COOLDOWN
	-- Belohnung auslosen: Luftballon, Zuckerwatte oder Coins (Coins, wenn beide Hände voll sind)
	local roll = math.random(1, 3)
	local Stall = Services.StallService
	if roll == 1 and Stall.GiveItem(player, "BalloonStall") then
		return { correct = true, reward = "BalloonStall" }
	elseif roll == 2 and Stall.GiveItem(player, "CottonCandy") then
		return { correct = true, reward = "CottonCandy" }
	end
	local amount = math.random(Config.QUIZ_COINS_MIN, Config.QUIZ_COINS_MAX)
	Services.EconomyService.AddCoins(player, amount)
	return { correct = true, reward = "coins", amount = amount }
end

---------------------------------------------------------------------------
-- Maskottchen im Park
---------------------------------------------------------------------------
function MascotService.StopPlot(plot)
	local list = active[plot]
	active[plot] = nil
	for _, state in ipairs(list or {}) do
		state.running = false
		if state.model then
			state.model:Destroy()
		end
	end
end

local spawnMascot

-- Alle freigeschalteten Maskottchen laufen gleichzeitig durch den Park
function MascotService.StartPlot(plot)
	MascotService.StopPlot(plot)
	local owned = plot.data and plot.data.mascots
	if type(owned) ~= "table" then
		return
	end
	local list = {}
	active[plot] = list
	for i, info in ipairs(Config.Mascots) do
		if owned[info.id] and isMascot(info.id) then
			-- leicht versetzt starten, damit sie nicht alle auf einem Haufen loslaufen
			task.delay((i - 1) * 2, function()
				if active[plot] == list then
					local state = spawnMascot(plot, info.id)
					if state then
						table.insert(list, state)
					end
				end
			end)
		end
	end
end

spawnMascot = function(plot, id)
	local ok, model = pcall(ModelFactory.Build, id)
	if not ok or not model then
		warn("[MascotService] Modell fehlt:", id, model)
		return
	end
	model.Name = "Mascot"
	model:SetAttribute("MascotId", id)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
		end
	end
	local state = {
		id = id,
		plot = plot,
		model = model,
		limbs = {},
		pauseUntil = 0,
		cf = CFrame.new(),
	}
	-- Ruhelage der Gelenke relativ zum Modell merken
	local pivot = model:GetPivot()
	for _, name in ipairs(LIMBS) do
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("Model") then
			state.limbs[name] = pivot:Inverse() * limb:GetPivot()
		end
	end
	-- Ansprechen -> Quiz
	local torso = model:FindFirstChild("Torso")
	local anchor = (torso and torso.PrimaryPart) or model.PrimaryPart
	if torso then
		torso:SetAttribute("ItemId", id)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MascotPrompt"
	prompt.ActionText = "❓"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 40)
	prompt:SetAttribute("TextKey", "mascot_talk")
	prompt.Parent = anchor
	prompt.Triggered:Connect(function(player)
		if state.running then
			startQuiz(player, plot, state)
		end
	end)
	model.Parent = plot.guestsFolder
	state.running = true
	task.spawn(function()
		local okLoop, err = pcall(walkLoop, plot, state)
		if not okLoop then
			warn("[MascotService] Lauf-Fehler:", err)
		end
	end)
	return state
end

-- Besitzer hat Maskottchen gewechselt
function MascotService.Refresh(player)
	local plot = Services.PlotService.GetPlotOfPlayer(player)
	if plot and not plot.isCopy then
		MascotService.StartPlot(plot)
	end
end

local function unlock(player, id, useRobux)
	local data = Services.DataService.Get(player)
	local info = type(id) == "string" and Config.MascotInfo(id)
	if not data or not info then
		return false
	end
	data.mascots = data.mascots or {}
	if data.mascots[id] then
		return true
	end
	if useRobux then
		return Services.MonetizationService.PromptMascot(player, id)
	end
	if (data.reputation or 0) < info.level then
		Services.EconomyService.Notify(player, "msg_mascot_level", info.level)
		return false
	end
	if info.coins > 0 and not Services.EconomyService.TrySpend(player, info.coins) then
		Services.EconomyService.Notify(player, "msg_not_enough_coins")
		return false
	end
	data.mascots[id] = true
	data.activeMascot = id
	Services.EconomyService.MarkDirty(player)
	Services.EconomyService.Notify(player, "msg_mascot_unlocked", Catalog.Name(id, data.lang))
	MascotService.Refresh(player)
	return true
end

local function selectMascot(player, id)
	local data = Services.DataService.Get(player)
	if not data then
		return false
	end
	if id == "" then
		data.activeMascot = ""
	elseif isMascot(id) and data.mascots and data.mascots[id] then
		data.activeMascot = id
	else
		return false
	end
	Services.EconomyService.MarkDirty(player)
	MascotService.Refresh(player)
	return true
end

function MascotService.Init(services)
	Services = services
end

function MascotService.Start()
	Remotes.Get("MascotUnlock").OnServerInvoke = function(player, id, useRobux)
		return unlock(player, id, useRobux == true)
	end
	Remotes.Get("MascotSelect").OnServerInvoke = function(player, id)
		if type(id) ~= "string" then
			return false
		end
		return selectMascot(player, id)
	end
	Remotes.Get("QuizAnswer").OnServerInvoke = function(player, choice)
		return answerQuiz(player, choice)
	end
	Players.PlayerRemoving:Connect(function(player)
		quizzes[player] = nil
		cooldownUntil[player] = nil
	end)
end

return MascotService
