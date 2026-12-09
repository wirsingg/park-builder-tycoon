--[[
	Bowlingbahn: 2 Bahnen, allein oder als Gruppe (bis 4 Spieler, abwechselnd).
	- Startfeld vorne: "Allein bowlen" oder "Mit Freunden" (Gruppe wartet bis 10 Sek., "Los!" startet sofort)
	- Wer dran ist, bekommt unten eine Ziel-Leiste und "Werfen!" (Handy + PC)
	- 5 Frames, je 2 Würfe. Punkte = umgeworfene Pins, Strike +10, Spare +5
	- Ticketpreis pro Spiel wie bei Fahrgeschäften (Besitzer spielt gratis)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Remotes = require(Shared.Remotes)
local Audio = require(Shared.Audio)
local MeshLibrary = require(Shared.MeshLibrary)

local BowlingService = {}

local Services
local alleys = {}
local playerGame = {} -- [player] = lane

local FRAMES = 5
local MAX_PLAYERS = 4
local JOIN_SECONDS = 10
local TURN_SECONDS = 25

-- Ein-/Ausblenden über MeshLibrary (funktioniert mit und ohne Blender-Mesh)
local function setVisible(part, visible)
	if MeshLibrary.SetVisible then
		MeshLibrary.SetVisible(part, visible)
	else
		part.Transparency = visible and 0 or 1
	end
end

local function countUp(lane)
	local n = 0
	for _, pin in ipairs(lane.pins) do
		if pin.up then
			n = n + 1
		end
	end
	return n
end

local function resetPins(lane)
	for _, pin in ipairs(lane.pins) do
		pin.up = true
		pin.part.CFrame = pin.home
		setVisible(pin.part, true)
	end
	lane.ball.CFrame = lane.ballHome
	setVisible(lane.ball, true)
end

local function currentPlayer(game_)
	return game_.players[game_.turn]
end

local function boardText(lane)
	local g = lane.game
	if not g then
		return "🎳"
	end
	local lines = {}
	if g.state == "joining" then
		table.insert(lines, string.format("🎉 %d/%d", #g.players, MAX_PLAYERS))
	elseif g.state == "done" then
		table.insert(lines, "🏆")
	else
		table.insert(lines, string.format("%d/%d", math.min(g.frame, FRAMES), FRAMES))
	end
	for i, p in ipairs(g.players) do
		local mark = (g.state == "playing" and i == g.turn) and "▶ " or ""
		table.insert(lines, mark .. p.DisplayName .. "  " .. (g.scores[p] or 0))
	end
	return table.concat(lines, "\n")
end

-- Zustand an alle Spieler der Bahn schicken + Anzeigetafel
local function sendAll(lane)
	if lane.board then
		lane.board.Text = boardText(lane)
	end
	local g = lane.game
	if not g then
		return
	end
	local list = {}
	for _, p in ipairs(g.players) do
		table.insert(list, { name = p.DisplayName, score = g.scores[p] or 0, userId = p.UserId })
	end
	local now = os.clock()
	for _, p in ipairs(g.players) do
		Remotes.Get("Bowling"):FireClient(p, {
			active = true,
			state = g.state,
			frame = math.min(g.frame, FRAMES),
			frames = FRAMES,
			throwNo = g.throwNo,
			players = list,
			turnName = (g.state == "playing" and currentPlayer(g)) and currentPlayer(g).DisplayName or "",
			yourTurn = g.state == "playing" and currentPlayer(g) == p and not lane.animating,
			secondsLeft = math.max(0, math.ceil(((g.state == "joining") and g.deadline or (g.turnDeadline or now)) - now)),
			pinsUp = countUp(lane),
			party = g.party,
			winner = g.winner,
		})
	end
end

local function clearGame(lane)
	local g = lane.game
	lane.game = nil
	if g then
		for _, p in ipairs(g.players) do
			if playerGame[p] == lane then
				playerGame[p] = nil
				Remotes.Get("Bowling"):FireClient(p, { active = false })
			end
		end
	end
	resetPins(lane)
	sendAll(lane)
end

local function startGame(lane)
	local g = lane.game
	g.state = "playing"
	g.frame = 1
	g.turn = 1
	g.throwNo = 1
	g.turnDeadline = os.clock() + TURN_SECONDS
	resetPins(lane)
	sendAll(lane)
end

local function finishGame(lane)
	local g = lane.game
	g.state = "done"
	local best, bestScore = nil, -1
	for _, p in ipairs(g.players) do
		if (g.scores[p] or 0) > bestScore then
			best, bestScore = p, g.scores[p] or 0
		end
	end
	g.winner = best and best.DisplayName or ""
	for _, p in ipairs(g.players) do
		Services.EconomyService.Notify(p, (#g.players > 1) and "bowl_winner" or "bowl_done", g.winner, bestScore)
	end
	Audio.PlayAt("build_done", lane.start)
	sendAll(lane)
	task.delay(6, function()
		if lane.game == g then
			clearGame(lane)
		end
	end)
end

local function nextTurn(lane)
	local g = lane.game
	resetPins(lane)
	g.throwNo = 1
	g.turn = g.turn + 1
	if g.turn > #g.players then
		g.turn = 1
		g.frame = g.frame + 1
	end
	if g.frame > FRAMES then
		finishGame(lane)
		return
	end
	g.turnDeadline = os.clock() + TURN_SECONDS
	sendAll(lane)
end

-- Wurf ausführen (aim 0..1, 0.5 = Mitte)
local function doThrow(lane, player, aim)
	local g = lane.game
	if not g or g.state ~= "playing" or currentPlayer(g) ~= player or lane.animating then
		return false
	end
	aim = math.clamp(tonumber(aim) or 0.5, 0, 1)
	local acc = 1 - math.abs(aim - 0.5) * 2
	local standing = countUp(lane)
	local knocked
	if g.throwNo == 1 then
		knocked = math.floor(standing * (0.35 + 0.65 * acc ^ 1.2) + (math.random() * 3 - 1.5) + 0.5)
		if acc > 0.92 and math.random() < 0.55 then
			knocked = standing
		end
	else
		knocked = math.floor(standing * (0.3 + 0.6 * acc) + (math.random() * 2 - 1) + 0.5)
		if acc > 0.85 and math.random() < 0.45 then
			knocked = standing
		end
	end
	knocked = math.clamp(knocked, 0, standing)
	lane.animating = true
	sendAll(lane)
	-- Kugel rollen lassen
	local offset = (aim - 0.5) * 3.4
	local target = lane.pinCenter * CFrame.new(offset * 0.6, 0, 1.5)
	local mid = lane.ballHome:Lerp(target, 0.5) * CFrame.new(offset, 0, 0)
	Audio.PlayAt("ride_whoosh", lane.ball, 0.5)
	TweenService:Create(lane.ball, TweenInfo.new(0.7, Enum.EasingStyle.Linear), { CFrame = mid }):Play()
	task.wait(0.7)
	TweenService:Create(lane.ball, TweenInfo.new(0.6, Enum.EasingStyle.Linear), { CFrame = target }):Play()
	task.wait(0.6)
	-- Pins umfallen lassen (zufällige stehende Pins)
	local up = {}
	for _, pin in ipairs(lane.pins) do
		if pin.up then
			table.insert(up, pin)
		end
	end
	for i = #up, 2, -1 do
		local j = math.random(1, i)
		up[i], up[j] = up[j], up[i]
	end
	for k = 1, knocked do
		local pin = up[k]
		pin.up = false
		local fall = pin.home * CFrame.new(math.random() - 0.5, -0.6, -0.8) * CFrame.Angles(0, 0, math.rad(math.random(60, 100)) * ((math.random() < 0.5) and 1 or -1))
		TweenService:Create(pin.part, TweenInfo.new(0.35), { CFrame = fall }):Play()
	end
	if knocked > 0 then
		Audio.PlayAt("bump", lane.ball, math.clamp(knocked / 10, 0.4, 1))
	end
	setVisible(lane.ball, false)
	task.wait(0.9)
	for _, pin in ipairs(lane.pins) do
		if not pin.up then
			setVisible(pin.part, false)
		end
	end
	lane.ball.CFrame = lane.ballHome
	setVisible(lane.ball, true)
	lane.animating = false
	if lane.game ~= g then
		return true
	end
	-- Punkte
	g.scores[player] = (g.scores[player] or 0) + knocked
	local allDown = countUp(lane) == 0
	if g.throwNo == 1 and allDown then
		g.scores[player] = g.scores[player] + 10
		Services.EconomyService.Notify(player, "bowl_strike")
		for _, p in ipairs(g.players) do
			if p ~= player then
				Services.EconomyService.Notify(p, "bowl_strike_other", player.DisplayName)
			end
		end
		nextTurn(lane)
	elseif g.throwNo == 1 then
		g.throwNo = 2
		g.turnDeadline = os.clock() + TURN_SECONDS
		Services.EconomyService.Notify(player, "bowl_pins", knocked)
		sendAll(lane)
	else
		if allDown then
			g.scores[player] = g.scores[player] + 5
			Services.EconomyService.Notify(player, "bowl_spare")
		else
			Services.EconomyService.Notify(player, "bowl_pins", knocked)
		end
		nextTurn(lane)
	end
	return true
end

function BowlingService.Leave(player)
	local lane = playerGame[player]
	if not lane then
		return false
	end
	playerGame[player] = nil
	local g = lane.game
	Remotes.Get("Bowling"):FireClient(player, { active = false })
	if not g then
		return true
	end
	for i, p in ipairs(g.players) do
		if p == player then
			table.remove(g.players, i)
			if g.state == "playing" then
				if i < g.turn then
					g.turn = g.turn - 1
				elseif i == g.turn and not lane.animating then
					if g.turn > #g.players then
						g.turn = 1
						g.frame = g.frame + 1
					end
					g.throwNo = 1
					resetPins(lane)
					g.turnDeadline = os.clock() + TURN_SECONDS
				end
			end
			break
		end
	end
	if #g.players == 0 then
		clearGame(lane)
	elseif g.state == "playing" and g.frame > FRAMES then
		finishGame(lane)
	else
		sendAll(lane)
	end
	return true
end

local function join(player, alley, lane, mode)
	if playerGame[player] then
		Services.EconomyService.Notify(player, "bowl_already")
		return
	end
	local g = lane.game
	if g and (g.state ~= "joining" or mode == "solo" or #g.players >= MAX_PLAYERS) then
		Services.EconomyService.Notify(player, "bowl_busy")
		return
	end
	local price = 0
	if alley.plot.ownerUserId ~= player.UserId then
		price = Catalog.PriceOf(alley.entry.data)
	end
	if price > 0 then
		if not Services.EconomyService.TrySpend(player, price) then
			Services.EconomyService.Notify(player, "msg_not_enough_coins")
			return
		end
		Services.EconomyService.CreditOwner(alley.plot, price, true)
		Services.EconomyService.Notify(player, "paid_ticket", price)
	end
	if not g then
		g = { players = {}, scores = {}, state = "joining", party = mode == "party", deadline = os.clock() + JOIN_SECONDS }
		lane.game = g
	end
	table.insert(g.players, player)
	g.scores[player] = 0
	playerGame[player] = lane
	if mode == "solo" or #g.players >= MAX_PLAYERS then
		startGame(lane)
	else
		Services.EconomyService.Notify(player, "bowl_party_joined")
		sendAll(lane)
	end
end

function BowlingService.Register(plot, entry)
	local model = entry.model
	local alley = { plot = plot, entry = entry, model = model, lanes = {}, alive = true, riders = {}, reserved = {}, bowling = true }
	for laneIndex = 1, 2 do
		local lane = { index = laneIndex, pins = {} }
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d:GetAttribute("Lane") == laneIndex then
				if d.Name == "BowlingPin" then
					table.insert(lane.pins, { part = d, home = d.CFrame, index = d:GetAttribute("Index") or 0, up = true })
				elseif d.Name == "BowlingBall" then
					lane.ball = d
					lane.ballHome = d.CFrame
				elseif d.Name == "ScoreBoard" then
					local gui = d:FindFirstChild("Score")
					lane.board = gui and gui:FindFirstChild("Label")
				elseif d.Name == "LaneStart" .. laneIndex then
					lane.start = d
				end
			end
		end
		table.sort(lane.pins, function(a, b)
			return a.index < b.index
		end)
		if lane.ball and lane.start and #lane.pins > 0 then
			lane.pinCenter = lane.pins[1].home
			local function addPrompt(name, key, mode, offset)
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = name
				prompt.ActionText = "🎳"
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 10
				prompt.RequiresLineOfSight = false
				prompt.UIOffset = Vector2.new(0, offset)
				prompt.KeyboardKeyCode = (mode == "party") and Enum.KeyCode.F or Enum.KeyCode.E
				prompt:SetAttribute("TextKey", key)
				prompt:SetAttribute("Price", Catalog.PriceOf(entry.data))
				prompt:SetAttribute("Owner", plot.ownerUserId)
				prompt.Parent = lane.start
				prompt.Triggered:Connect(function(player)
					join(player, alley, lane, mode)
				end)
				return prompt
			end
			lane.prompts = { addPrompt("BowlSolo", "bowl_solo", "solo", -40), addPrompt("BowlParty", "bowl_party", "party", 40) }
			alley.lanes[laneIndex] = lane
			resetPins(lane)
			sendAll(lane)
		end
	end
	table.insert(alleys, alley)
	return alley
end

function BowlingService.RefreshPrice(alley)
	for _, lane in pairs(alley.lanes) do
		for _, prompt in ipairs(lane.prompts or {}) do
			prompt:SetAttribute("Price", Catalog.PriceOf(alley.entry.data))
		end
	end
end

function BowlingService.Unregister(alley)
	alley.alive = false
	for _, lane in pairs(alley.lanes) do
		clearGame(lane)
	end
	for i, a in ipairs(alleys) do
		if a == alley then
			table.remove(alleys, i)
			break
		end
	end
end

function BowlingService.Init(services)
	Services = services
end

function BowlingService.Start()
	Remotes.Get("BowlingThrow").OnServerInvoke = function(player, aim)
		local lane = playerGame[player]
		if not lane then
			return false
		end
		return doThrow(lane, player, aim)
	end
	Remotes.Get("BowlingGo").OnServerInvoke = function(player)
		local lane = playerGame[player]
		if lane and lane.game and lane.game.state == "joining" then
			startGame(lane)
			return true
		end
		return false
	end
	Remotes.Get("BowlingLeave").OnServerInvoke = function(player)
		return BowlingService.Leave(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		BowlingService.Leave(player)
	end)
	-- Zeitsteuerung: Gruppe starten, Zeit für den Wurf abgelaufen -> automatisch werfen
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for _, alley in ipairs(alleys) do
				for _, lane in pairs(alley.lanes) do
					local g = lane.game
					if g and g.state == "joining" and now >= g.deadline then
						startGame(lane)
					elseif g and g.state == "playing" and not lane.animating and now >= (g.turnDeadline or now) then
						local p = currentPlayer(g)
						if p then
							task.spawn(doThrow, lane, p, math.random())
						end
					elseif g and (g.state == "joining" or g.state == "playing") and not lane.animating then
						sendAll(lane) -- Countdown aktualisieren
					end
				end
			end
		end
	end)
end

return BowlingService
