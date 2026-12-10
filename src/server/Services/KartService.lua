--[[
	Große Kartbahn (Special)
	- 6 Karts. Gefahren wird mit Client-Physik: Der Fahrer besitzt die Physik seines Karts,
	  KartController (Client) setzt Geschwindigkeit/Richtung aus VehicleSeat-Eingaben und den Tuning-Werten
	  (Attribute TopSpeed/Accel/Grip am Kart). Der Server zählt Runden und Zeiten über die Streckenposition.
	- "Allein fahren": freies Training (3 Min.), jederzeit dazukommen, jede Runde wird gestoppt.
	- "Rennen fahren": Startaufstellung sammelt bis zu 6 Fahrer (20 Sek. oder 🚀 Los! ab 2), Ampel,
	  3 Runden, Platzierung, Coins für die Plätze.
	- Bestzeiten-Tafel: schnellste Runde je Spieler auf diesem Server.
	- Tuning-Werkstatt (Boxengasse / Kiosk): Motor, Reifen, Lackierung kaufen und auswählen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local KartTrack = require(Shared.KartTrack)
local Audio = require(Shared.Audio)

local KartService = {}

local Services
local tracks = {} -- Liste aller Kartbahnen
local driverTrack = {} -- [player] = track
local bestLaps = {} -- [userId] = { name, time } (Server-Bestzeiten)

local K = Config.Kart
local TICK = 0.1

local function now()
	return workspace:GetServerTimeNow()
end

local function fmt(t)
	if not t then
		return "–"
	end
	local m = math.floor(t / 60)
	local s = t - m * 60
	return string.format("%d:%05.2f", m, s)
end
KartService.Format = fmt

---------------------------------------------------------------------------
-- Tuning
---------------------------------------------------------------------------
local function kartData(player)
	local data = Services.DataService.Get(player)
	if not data then
		return nil
	end
	if type(data.kart) ~= "table" then
		data.kart = { engine = "E1", tire = "T1", skin = "Red", owned = {} }
	end
	local k = data.kart
	k.owned = k.owned or {}
	k.owned.E1, k.owned.T1, k.owned.Red, k.owned.Blue = true, true, true, true
	return k, data
end

-- Tuning des Spielers auf ein Kart übertragen (Werte + Farben)
local function applyTuning(kart, player)
	local k = kartData(player)
	if not k then
		return
	end
	local engine = Config.KartPart(K.Engines, k.engine)
	local tire = Config.KartPart(K.Tires, k.tire)
	local skin = Config.KartPart(K.Skins, k.skin)
	kart.model:SetAttribute("TopSpeed", engine.top)
	kart.model:SetAttribute("Accel", engine.accel * (0.95 + 0.05 * tire.grip))
	kart.model:SetAttribute("Grip", tire.grip)
	for _, d in ipairs(kart.model:GetDescendants()) do
		if d:IsA("BasePart") then
			if d:GetAttribute("KartSkin") or d.Name == "Paint" then
				d.Color = skin.color
			elseif d:GetAttribute("KartRim") then
				d.Color = skin.rim
			elseif d:GetAttribute("KartTire") then
				d.Color = tire.color
			end
		end
	end
end

local function shop(player, action, id)
	local k, data = kartData(player)
	if not k or type(id) ~= "string" then
		return false
	end
	local list, field
	for _, entry in ipairs({ { K.Engines, "engine" }, { K.Tires, "tire" }, { K.Skins, "skin" } }) do
		for _, item in ipairs(entry[1]) do
			if item.id == id then
				list, field = entry[1], entry[2]
			end
		end
	end
	if not list then
		return false
	end
	local item = Config.KartPart(list, id)
	if action == "robux" then
		if item.product then
			return Services.MonetizationService.PromptProduct(player, item.product)
		end
		return false
	end
	if not k.owned[id] then
		if action ~= "buy" then
			return false
		end
		if (item.cost or 0) > 0 and not Services.EconomyService.TrySpend(player, item.cost) then
			Services.EconomyService.Notify(player, "msg_not_enough_coins")
			return false
		end
		k.owned[id] = true
		Services.EconomyService.Notify(player, "msg_kart_bought")
	end
	k[field] = id
	Services.EconomyService.MarkDirty(player)
	-- sitzt der Spieler gerade im Kart: sofort übernehmen
	local track = driverTrack[player]
	local racer = track and track.racers[player]
	if racer then
		applyTuning(racer.kart, player)
	end
	return true
end

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------
local function updateBoards()
	local list = {}
	for userId, rec in pairs(bestLaps) do
		table.insert(list, { userId = userId, name = rec.name, time = rec.time })
	end
	table.sort(list, function(a, b)
		return a.time < b.time
	end)
	local lines = { "🏆 BESTZEITEN / BEST LAPS" }
	for i = 1, math.min(8, #list) do
		local medal = (i == 1) and "🥇" or (i == 2) and "🥈" or (i == 3) and "🥉" or (i .. ".")
		table.insert(lines, medal .. "  " .. list[i].name .. "   " .. fmt(list[i].time))
	end
	if #list == 0 then
		table.insert(lines, "—")
	end
	local text = table.concat(lines, "\n")
	for _, track in ipairs(tracks) do
		local board = track.model:FindFirstChild("Leaderboard", true)
		if board then
			for _, gui in ipairs(board:GetChildren()) do
				local label = gui:IsA("SurfaceGui") and gui:FindFirstChild("Label")
				if label then
					label.Text = text
				end
			end
		end
	end
end

local function setLights(track, count, green)
	for k = 1, 3 do
		local light = track.model:FindFirstChild("StartLight" .. k, true)
		if light then
			if green then
				light.Color = Color3.fromRGB(80, 230, 90)
			elseif k <= count then
				light.Color = Color3.fromRGB(240, 60, 60)
			else
				light.Color = Color3.fromRGB(60, 60, 70)
			end
		end
	end
end

local function gantryText(track, text)
	local bar = track.model:FindFirstChild("GantryBar", true)
	if bar then
		for _, gui in ipairs(bar:GetChildren()) do
			local label = gui:IsA("SurfaceGui") and gui:FindFirstChild("Label")
			if label then
				label.Text = text
			end
		end
	end
end

-- Platzierung im Rennen nach gefahrener Strecke
local function standings(track)
	local list = {}
	for _, racer in pairs(track.racers) do
		table.insert(list, racer)
	end
	table.sort(list, function(a, b)
		if a.finishedAt and b.finishedAt then
			return a.finishedAt < b.finishedAt
		elseif a.finishedAt or b.finishedAt then
			return a.finishedAt ~= nil
		end
		return a.dist > b.dist
	end)
	return list
end

local function send(track, player, extra)
	local racer = track.racers[player]
	local session = track.session
	local msg = { active = racer ~= nil }
	if racer and session then
		local list = standings(track)
		local position = 1
		for i, r in ipairs(list) do
			if r == racer then
				position = i
			end
		end
		msg.mode = session.mode
		msg.state = session.state
		msg.goAt = session.goAt
		msg.lap = racer.lap
		msg.laps = (session.mode == "race") and K.RACE_LAPS or nil
		msg.lapStart = racer.lapStart
		msg.lastLap = racer.lastLap
		msg.best = racer.best
		msg.position = position
		msg.total = #list
		msg.lobbyUntil = session.lobbyUntil
		msg.endsAt = racer.endsAt
		msg.finished = racer.finishedAt ~= nil
		msg.canGo = session.mode == "race" and session.state == "lobby" and #list >= 2
	end
	for k, v in pairs(extra or {}) do
		msg[k] = v
	end
	Remotes.Get("Kart"):FireClient(player, msg)
end

local function sendAll(track, extra)
	for player in pairs(track.racers) do
		send(track, player, extra)
	end
end

---------------------------------------------------------------------------
-- Karts
---------------------------------------------------------------------------
local function setAnchored(kart, anchored)
	for _, p in ipairs(kart.model:GetDescendants()) do
		-- Räder hängen per Motor6D am Chassis und bleiben lose (drehen sich auch im verankerten Kart)
		if p:IsA("BasePart") and not p:GetAttribute("KartWheelPart") then
			p.Anchored = anchored
			if anchored then
				p.AssemblyLinearVelocity = Vector3.zero
				p.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end
end


-- Räder drehbar machen: je Rad eine unsichtbare Nabe (Motor6D am Chassis), Reifen + Felge daran geschweißt.
-- Die Clients setzen Motor6D.Transform (rollen + Vorderräder lenken), siehe KartController.
local D = KartTrack.DIM
local WHEELS = {
	{ name = "FL", pos = Vector3.new(-D.WHEEL_X, D.WHEEL_Y, D.WHEEL_Z_FRONT), front = true },
	{ name = "FR", pos = Vector3.new(D.WHEEL_X, D.WHEEL_Y, D.WHEEL_Z_FRONT), front = true },
	{ name = "RL", pos = Vector3.new(-D.WHEEL_X, D.WHEEL_Y, D.WHEEL_Z_REAR), front = false },
	{ name = "RR", pos = Vector3.new(D.WHEEL_X, D.WHEEL_Y, D.WHEEL_Z_REAR), front = false },
}

local function rigWheels(kart)
	local chassis = kart.chassis
	local cf = chassis.CFrame
	local groups = {}
	for _, d in ipairs(kart.model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= chassis and (d:GetAttribute("KartTire") or d:GetAttribute("KartRim") or d.Name == "Tire" or d.Name == "Rim") then
			local localPos = cf:PointToObjectSpace(d.Position)
			local best, bestD = nil, 1.3 * KartTrack.PROP
			for i, w in ipairs(WHEELS) do
				local dist = Vector3.new(localPos.X - w.pos.X, 0, localPos.Z - w.pos.Z).Magnitude
				if dist < bestD then
					best, bestD = i, dist
				end
			end
			if best then
				groups[best] = groups[best] or {}
				table.insert(groups[best], d)
			end
		end
	end
	for i, w in ipairs(WHEELS) do
		local parts = groups[i]
		if parts then
			-- Mitte und Radius aus dem größten Teil (Reifen)
			local big = parts[1]
			for _, p in ipairs(parts) do
				if p.Size.Magnitude > big.Size.Magnitude then
					big = p
				end
			end
			local center = cf:PointToObjectSpace(big.Position)
			local hub = Instance.new("Part")
			hub.Name = "WheelHub" .. w.name
			hub.Size = Vector3.new(0.2, 0.2, 0.2)
			hub.Transparency = 1
			hub.CanCollide = false
			hub.CanTouch = false
			hub.CanQuery = false
			hub.Massless = true
			hub.CFrame = cf * CFrame.new(center)
			hub:SetAttribute("KartWheelPart", true)
			hub:SetAttribute("Radius", math.max(big.Size.Y, big.Size.Z) / 2)
			hub:SetAttribute("Front", w.front)
			hub.Parent = kart.model
			for _, p in ipairs(parts) do
				-- alte Verbindung zum Chassis lösen
				for _, j in ipairs(kart.model:GetDescendants()) do
					if (j:IsA("WeldConstraint") or j:IsA("JointInstance")) and (j.Part0 == p or j.Part1 == p) then
						j:Destroy()
					end
				end
				p.Anchored = false
				p.Massless = true
				p.CanCollide = false
				p:SetAttribute("KartWheelPart", true)
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = hub
				weld.Part1 = p
				weld.Parent = p
			end
			hub.Anchored = false
			local motor = Instance.new("Motor6D")
			motor.Name = "WheelMotor"
			motor.Part0 = chassis
			motor.Part1 = hub
			motor.C0 = CFrame.new(center)
			motor.C1 = CFrame.new()
			motor.Parent = hub
		end
	end
	CollectionService:AddTag(kart.model, "KartVehicle")
end

local function freeKart(track)
	for _, kart in ipairs(track.karts) do
		if not kart.racer and not kart.npc then
			return kart
		end
	end
	return nil
end

local function placeOnGrid(track, kart, slot)
	setAnchored(kart, true)
	kart.model:PivotTo(track.base * KartTrack.GRID[slot] * CFrame.new(0, D.KART_RIDE, 0))
end

local function lockKart(kart, locked)
	kart.model:SetAttribute("Locked", locked)
end

local function engineOn(kart, on)
	if kart.engine then
		Audio.SetPlaying(kart.engine, on)
	end
end


---------------------------------------------------------------------------
-- NPC-Gäste: zahlen Ticket, steigen in ein freies Kart und fahren 2 Runden auf der Ideallinie.
-- Server-gesteuert (verankert, ohne Kollision), damit sie Spieler nie blockieren.
-- Spieler haben Vorrang: Rennen beenden alle NPC-Fahrten, beim Training wird notfalls ein Kart frei gemacht.
---------------------------------------------------------------------------
local NPC_LAPS = 2

local function setNpcCollision(kart, ghost)
	for _, p in ipairs(kart.model:GetDescendants()) do
		if p:IsA("BasePart") then
			if ghost then
				p:SetAttribute("KartCollide", p.CanCollide)
				p.CanCollide = false
			else
				local c = p:GetAttribute("KartCollide")
				if c ~= nil then
					p.CanCollide = c
					p:SetAttribute("KartCollide", nil)
				end
			end
		end
	end
end

local function endNpc(track, kart)
	local npc = kart.npc
	if not npc then
		return
	end
	kart.npc = nil
	local humanoid = npc.humanoid
	if humanoid and humanoid.Parent then
		humanoid.Sit = false
		local weld = kart.seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	engineOn(kart, false)
	setNpcCollision(kart, false)
	placeOnGrid(track, kart, kart.index)
end

local function endAllNpcs(track)
	for _, kart in ipairs(track.karts) do
		endNpc(track, kart)
	end
end

local function npcStep(track, dt)
	local length = KartTrack.Length()
	for _, kart in ipairs(track.karts) do
		local npc = kart.npc
		if npc then
			local humanoid = npc.humanoid
			if not humanoid.Parent or humanoid.Health <= 0 or (os.clock() - npc.started > 1.5 and humanoid.SeatPart ~= kart.seat) or npc.driven >= NPC_LAPS * length then
				endNpc(track, kart)
			else
				-- vorausschauend in Kurven bremsen
				local _, dirNow = KartTrack.At(npc.s)
				local _, dirAhead = KartTrack.At(npc.s + 10)
				local bend = math.clamp((1 - dirNow:Dot(dirAhead)) * 4, 0, 1)
				local target = npc.top * (1 - 0.45 * bend)
				if npc.speed < target then
					npc.speed = math.min(target, npc.speed + 14 * dt)
				else
					npc.speed = math.max(target, npc.speed - 30 * dt)
				end
				npc.s = npc.s + npc.speed * dt
				npc.driven = npc.driven + npc.speed * dt
				-- von der Startposition sanft auf die eigene Linie
				npc.offset = npc.offset + (npc.line - npc.offset) * math.min(1, dt * 0.8)
				local pos, dir = KartTrack.At(npc.s)
				local p = pos + KartTrack.Normal(dir) * npc.offset + Vector3.new(0, KartTrack.SURFACE_Y + D.KART_RIDE, 0)
				kart.model:PivotTo(track.base * CFrame.lookAt(p, p + dir))
			end
		end
	end
end

-- Von GuestService über RideService.TryBoard
function KartService.NpcBoard(track, humanoid)
	if not track.alive then
		return false
	end
	if track.session and track.session.mode == "race" then
		return false -- Rennen laufen ohne NPCs
	end
	-- immer ein Kart für Spieler frei lassen
	local free = 0
	for _, k in ipairs(track.karts) do
		if not k.racer and not k.npc then
			free = free + 1
		end
	end
	if free < 2 then
		return false
	end
	local kart = freeKart(track)
	if not kart then
		return false
	end
	local slot = kart.index
	local slotS = (-4 - (math.ceil(slot / 2) - 1) * 6) * KartTrack.SCALE
	local side = (slot % 2 == 1) and -2.4 or 2.4 -- x SCALE unten
	kart.npc = {
		humanoid = humanoid,
		s = slotS,
		speed = 0,
		top = 20 + math.random() * 6,
		offset = side * KartTrack.SCALE,
		line = (math.random() - 0.5) * 3,
		driven = 0,
		started = os.clock(),
	}
	placeOnGrid(track, kart, slot)
	setNpcCollision(kart, true)
	if humanoid.Sit then
		humanoid.Sit = false
		task.wait()
	end
	kart.seat:Sit(humanoid)
	engineOn(kart, true)
	return true
end

function KartService.NpcRiding(track, humanoid)
	for _, kart in ipairs(track.karts) do
		if kart.npc and kart.npc.humanoid == humanoid then
			return true
		end
	end
	return false
end

-- Spieler will fahren, aber alle Karts sind belegt: ein NPC macht Platz
local function freeKartForPlayer(track)
	local kart = freeKart(track)
	if kart then
		return kart
	end
	for _, k in ipairs(track.karts) do
		if k.npc and not k.racer then
			endNpc(track, k)
			return k
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Fahrer
---------------------------------------------------------------------------
local function exitCFrame(track)
	local p = KartTrack.ENTRANCE
	local pos = (track.base * CFrame.new(p.X - 3, 3.5, p.Z - 1.5)).Position
	local center = track.base.Position + Vector3.new(0, 3.5, 0)
	return CFrame.lookAt(pos, Vector3.new(center.X, pos.Y, center.Z))
end

local function removeRacer(track, player, teleport)
	local racer = track.racers[player]
	if not racer then
		return
	end
	track.racers[player] = nil
	driverTrack[player] = nil
	local kart = racer.kart
	kart.racer = nil
	lockKart(kart, true)
	engineOn(kart, false)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
		local weld = kart.seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		local jp = humanoid:GetAttribute("KartJumpPower")
		if jp then
			humanoid.JumpPower = jp
			humanoid:SetAttribute("KartJumpPower", nil)
		end
	end
	kart.seat.Disabled = true
	task.delay(1.5, function()
		if kart.seat.Parent then
			kart.seat.Disabled = false
		end
	end)
	placeOnGrid(track, kart, kart.index)
	if player.Parent then
		Remotes.Get("Kart"):FireClient(player, { active = false })
		if teleport then
			local cf = exitCFrame(track)
			Remotes.Get("RideState"):FireClient(player, false, nil, cf)
			if character then
				task.defer(function()
					if character.Parent then
						character:PivotTo(cf)
					end
				end)
			end
		end
	end
	if next(track.racers) == nil then
		track.session = nil
		setLights(track, 0, false)
		gantryText(track, "🏎️")
	else
		sendAll(track)
	end
end

local function seatPlayer(track, player, kart, slot)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end
	placeOnGrid(track, kart, slot)
	applyTuning(kart, player)
	lockKart(kart, true)
	if humanoid.Sit then
		humanoid.Sit = false
		task.wait()
	end
	kart.seat:Sit(humanoid)
	engineOn(kart, true)
	humanoid:SetAttribute("KartJumpPower", humanoid.JumpPower)
	humanoid.JumpPower = 0
	Remotes.Get("RideState"):FireClient(player, true, track.entry.data.id)
	return true
end

local function release(track, kart, player)
	-- Kart freigeben: Physik an den Fahrer
	setAnchored(kart, false)
	pcall(function()
		kart.chassis:SetNetworkOwner(player)
	end)
	lockKart(kart, false)
end

local function newRacer(track, player, kart, slot)
	local s0 = (-4 - (math.ceil(slot / 2) - 1) * 6) * KartTrack.SCALE
	return {
		player = player,
		kart = kart,
		slot = slot,
		lap = 0,
		dist = s0,
		lastS = s0 % KartTrack.Length(),
		lapStart = nil,
		best = nil,
		lastLap = nil,
		joinedAt = now(),
	}
end

local function charge(track, player)
	local price = 0
	if track.plot.ownerUserId ~= player.UserId then
		price = Catalog.PriceOf(track.entry.data)
	end
	if price > 0 then
		if not Services.EconomyService.TrySpend(player, price) then
			Services.EconomyService.Notify(player, "msg_not_enough_coins")
			return false
		end
		Services.EconomyService.CreditOwner(track.plot, price, true)
		Services.EconomyService.Notify(player, "paid_ticket", price)
	end
	return true
end

local function join(player, track, mode)
	if driverTrack[player] then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if Services.RideService.IsPlayerRiding and Services.RideService.IsPlayerRiding(player) then
		return
	end
	local session = track.session
	if session and session.mode ~= mode then
		Services.EconomyService.Notify(player, (session.mode == "race") and "kart_busy_race" or "kart_busy_practice")
		return
	end
	if session and session.mode == "race" and session.state ~= "lobby" then
		Services.EconomyService.Notify(player, "kart_busy_race")
		return
	end
	if mode == "race" and not session then
		endAllNpcs(track) -- Rennen: alle Karts für Spieler
	end
	local kart = freeKartForPlayer(track)
	if not kart then
		Services.EconomyService.Notify(player, "ride_full")
		return
	end
	if not charge(track, player) then
		return
	end
	if not session then
		session = { mode = mode, state = (mode == "race") and "lobby" or "practice" }
		if mode == "race" then
			session.lobbyUntil = now() + K.LOBBY_SECONDS
		end
		track.session = session
	end
	-- Startplatz: im Rennen in Reihenfolge, im Training der Platz des Karts
	local slot = kart.index
	if mode == "race" then
		local used = 0
		for _ in pairs(track.racers) do
			used = used + 1
		end
		slot = used + 1
		-- Kart passend zum Startplatz wählen
		for _, k in ipairs(track.karts) do
			if not k.racer and not k.npc and k.index == slot then
				kart = k
			end
		end
	end
	local racer = newRacer(track, player, kart, slot)
	kart.racer = racer
	track.racers[player] = racer
	driverTrack[player] = track
	if not seatPlayer(track, player, kart, slot) then
		removeRacer(track, player, false)
		return
	end
	if mode == "practice" then
		-- eigene kleine Ampel: 3 Sek., dann los
		racer.goAt = now() + K.COUNTDOWN
		racer.endsAt = racer.goAt + K.PRACTICE_SECONDS
		send(track, player, { goAt = racer.goAt })
		task.delay(K.COUNTDOWN, function()
			if track.racers[player] == racer then
				release(track, kart, player)
				send(track, player)
			end
		end)
	else
		Services.EconomyService.Notify(player, "kart_race_joined")
		sendAll(track)
	end
end

local function startRace(track)
	local session = track.session
	if not session or session.mode ~= "race" or session.state ~= "lobby" then
		return
	end
	session.state = "countdown"
	session.goAt = now() + K.COUNTDOWN
	sendAll(track)
	task.spawn(function()
		for i = 1, K.COUNTDOWN do
			setLights(track, i, false)
			gantryText(track, tostring(K.COUNTDOWN - i + 1))
			Audio.PlayAt("ride_bell", track.model.PrimaryPart, 0.6)
			task.wait(1)
			if track.session ~= session then
				return
			end
		end
		setLights(track, 3, true)
		gantryText(track, "GO!")
		Audio.PlayAt("ride_horn", track.model.PrimaryPart)
		session.state = "racing"
		session.startedAt = now()
		for player, racer in pairs(track.racers) do
			racer.lapStart = session.startedAt
			release(track, racer.kart, player)
		end
		sendAll(track)
	end)
end

local function finishRace(track)
	local session = track.session
	if not session or session.state == "done" then
		return
	end
	session.state = "done"
	local list = standings(track)
	local results = {}
	for i, racer in ipairs(list) do
		local reward = 0
		if #list >= 2 and racer.finishedAt then
			reward = K.REWARDS[i] or 0
			if reward > 0 then
				Services.EconomyService.AddCoins(racer.player, reward)
			end
		end
		table.insert(results, {
			name = racer.player.DisplayName,
			time = racer.finishedAt and (racer.finishedAt - session.startedAt) or nil,
			best = racer.best,
			reward = reward,
		})
		lockKart(racer.kart, true)
	end
	gantryText(track, "🏁")
	sendAll(track, { results = results })
	task.delay(6, function()
		if track.session ~= session then
			return
		end
		local players = {}
		for player in pairs(track.racers) do
			table.insert(players, player)
		end
		for _, player in ipairs(players) do
			removeRacer(track, player, true)
		end
	end)
end

-- Runde beendet
local function lapDone(track, racer, t)
	local lapTime = t - (racer.lapStart or t)
	racer.lastLap = lapTime
	if not racer.best or lapTime < racer.best then
		racer.best = lapTime
	end
	local userId = racer.player.UserId
	local rec = bestLaps[userId]
	if not rec or lapTime < rec.time then
		bestLaps[userId] = { name = racer.player.DisplayName, time = lapTime }
		updateBoards()
		Remotes.Get("Kart"):FireClient(racer.player, { record = lapTime })
	end
	racer.lapStart = t
end

local function tick(track)
	local session = track.session
	if not session then
		return
	end
	local t = now()
	local length = KartTrack.Length()
	if session.mode == "race" and session.state == "lobby" and t >= session.lobbyUntil then
		local count = 0
		for _ in pairs(track.racers) do
			count = count + 1
		end
		if count >= 1 then
			startRace(track)
		end
	end
	local changed = false
	for player, racer in pairs(track.racers) do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		-- ausgestiegen oder gestorben?
		local seated = humanoid and humanoid.SeatPart == racer.kart.seat
		if not seated and humanoid and humanoid.Health > 0 and t - racer.joinedAt < 2 then
			-- gerade eingestiegen: kurz warten, bis das Sitzen angekommen ist
			seated = true
		end
		if not humanoid or humanoid.Health <= 0 or not seated then
			if not racer.leaving then
				racer.leaving = true
				task.defer(removeRacer, track, player, true)
			end
		else
			local localPos = track.base:PointToObjectSpace(racer.kart.chassis.Position)
			-- vom Kurs abgekommen / runtergefallen: zurück auf die Strecke
			if localPos.Y < -6 or math.abs(localPos.X) > KartTrack.SIZE.X / 2 + 2 or math.abs(localPos.Z) > KartTrack.SIZE.Z / 2 + 2 then
				local pos, dir = KartTrack.At(racer.lastS)
				racer.kart.model:PivotTo(track.base * CFrame.lookAt(pos + Vector3.new(0, 1, 0), pos + Vector3.new(0, 1, 0) + dir))
				racer.kart.chassis.AssemblyLinearVelocity = Vector3.zero
			end
			local s = KartTrack.Progress(localPos)
			local delta = s - racer.lastS
			if delta > length / 2 then
				delta = delta - length
			elseif delta < -length / 2 then
				delta = delta + length
			end
			-- nicht mehr als ein Stück auf einmal (gegen Sprünge/Abkürzungen)
			delta = math.clamp(delta, -8, 8)
			racer.lastS = s
			racer.dist = racer.dist + delta
			local racing = (session.mode == "practice" and racer.goAt and t >= racer.goAt) or session.state == "racing"
			if racing and not racer.finishedAt then
				if session.mode == "practice" then
					-- Training: erste Überquerung startet die Zeitnahme
					if not racer.lapStart and racer.dist >= 0 then
						racer.lapStart = t
						racer.lap = 1
						racer.nextLine = length
						changed = true
					elseif racer.lapStart and racer.dist >= racer.nextLine then
						lapDone(track, racer, t)
						racer.lap = racer.lap + 1
						racer.nextLine = racer.nextLine + length
						changed = true
					end
					if racer.endsAt and t >= racer.endsAt then
						Services.EconomyService.Notify(player, "kart_practice_over")
						racer.leaving = true
						task.defer(removeRacer, track, player, true)
					end
				else
					local lapsDone = math.max(0, math.floor(racer.dist / length))
					if racer.lap == 0 then
						racer.lap = 1
						changed = true
					end
					if lapsDone >= racer.lap then
						lapDone(track, racer, t)
						racer.lap = lapsDone + 1
						changed = true
						if lapsDone >= K.RACE_LAPS then
							racer.finishedAt = t
							racer.lap = K.RACE_LAPS
							lockKart(racer.kart, true)
							Services.EconomyService.Notify(player, "kart_finished")
							session.firstFinish = session.firstFinish or t
						end
					end
				end
			end
		end
	end
	if session.mode == "race" and session.state == "racing" then
		local allDone = true
		for _, racer in pairs(track.racers) do
			if not racer.finishedAt then
				allDone = false
			end
		end
		if allDone or (session.firstFinish and t - session.firstFinish > K.RACE_TIMEOUT) then
			finishRace(track)
		end
	end
	track.sendTimer = (track.sendTimer or 0) + TICK
	if changed or track.sendTimer >= 1 then
		track.sendTimer = 0
		sendAll(track)
	end
end

---------------------------------------------------------------------------
-- Registrierung (von RideService weitergereicht)
---------------------------------------------------------------------------
local function addPrompt(parent, name, key, icon, keyCode, offset, onTrigger)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = icon
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = keyCode
	prompt.UIOffset = Vector2.new(0, offset)
	prompt:SetAttribute("TextKey", key)
	prompt.Parent = parent
	prompt.Triggered:Connect(onTrigger)
	return prompt
end

function KartService.Register(plot, entry)
	local model = entry.model
	local track = {
		plot = plot,
		entry = entry,
		model = model,
		base = model:GetPivot(),
		karts = {},
		racers = {},
		alive = true,
		kart = true,
	}
	for i = 1, 6 do
		local m = model:FindFirstChild("Kart" .. i)
		if m and m.PrimaryPart then
			local seat = m:FindFirstChild("Seat", true)
			local kart = { model = m, chassis = m.PrimaryPart, seat = seat, index = i }
			pcall(rigWheels, kart)
			-- Antrieb (Werte setzt der Fahrer-Client)
			local att = Instance.new("Attachment")
			att.Name = "KartDrive"
			att.Parent = kart.chassis
			local lv = Instance.new("LinearVelocity")
			lv.Name = "KartVelocity"
			lv.Attachment0 = att
			lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
			lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
			lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
			lv.RelativeTo = Enum.ActuatorRelativeTo.World
			lv.MaxForce = kart.chassis.AssemblyMass * 400
			lv.PlaneVelocity = Vector2.zero
			lv.Parent = kart.chassis
			local align = Instance.new("AlignOrientation")
			align.Name = "KartAlign"
			align.Mode = Enum.OrientationAlignmentMode.OneAttachment
			align.Attachment0 = att
			align.MaxTorque = 1e6
			align.Responsiveness = 40
			align.CFrame = kart.chassis.CFrame.Rotation
			align.Parent = kart.chassis
			-- Motorgeräusch (vom Modell-/Sound-Paket: "engine_kart"), Tonhöhe setzt jeder Client
			local engine = Audio.Available("engine_kart") and Audio.Loop("engine_kart", kart.chassis)
			if engine then
				engine.Volume = engine.Volume * 0.6
				CollectionService:AddTag(engine, "KartEngine")
				kart.engine = engine
			end
			m:SetAttribute("Locked", true)
			table.insert(track.karts, kart)
			placeOnGrid(track, kart, i)
		end
	end
	local post = model:FindFirstChild("EntrancePost")
	if post then
		track.prompts = {
			addPrompt(post, "KartSolo", "kart_solo", "🏎️", Enum.KeyCode.E, -40, function(player)
				join(player, track, "practice")
			end),
			addPrompt(post, "KartRace", "kart_race", "🏁", Enum.KeyCode.F, 40, function(player)
				join(player, track, "race")
			end),
		}
		KartService.RefreshPrice(track)
	end
	for _, name in ipairs({ "TuningShop", "TuningKiosk" }) do
		local shopPart = model:FindFirstChild(name, true)
		if shopPart and shopPart:IsA("BasePart") then
			addPrompt(shopPart, "KartTuning", "kart_tuning", "🔧", Enum.KeyCode.E, 0, function(player)
				Remotes.Get("Kart"):FireClient(player, { shop = true })
			end)
		end
	end
	setLights(track, 0, false)
	gantryText(track, "🏎️")
	table.insert(tracks, track)
	updateBoards()
	task.spawn(function()
		while track.alive do
			local ok, err = pcall(tick, track)
			if not ok then
				warn("[KartService]", err)
			end
			task.wait(TICK)
		end
	end)
	return track
end

function KartService.RefreshPrice(track)
	for _, prompt in ipairs(track.prompts or {}) do
		prompt:SetAttribute("Price", Catalog.PriceOf(track.entry.data))
		prompt:SetAttribute("Owner", track.plot.ownerUserId)
	end
end

function KartService.Unregister(track)
	track.alive = false
	endAllNpcs(track)
	local players = {}
	for player in pairs(track.racers) do
		table.insert(players, player)
	end
	for _, player in ipairs(players) do
		removeRacer(track, player, true)
	end
	for i, t in ipairs(tracks) do
		if t == track then
			table.remove(tracks, i)
			break
		end
	end
end

function KartService.IsDriving(player)
	return driverTrack[player] ~= nil
end

function KartService.Leave(player)
	local track = driverTrack[player]
	if track then
		removeRacer(track, player, true)
		return true
	end
	return false
end

function KartService.Init(services)
	Services = services
end

function KartService.Start()
	RunService.Heartbeat:Connect(function(dt)
		for _, track in ipairs(tracks) do
			if track.alive then
				local ok, err = pcall(npcStep, track, dt)
				if not ok then
					warn("[KartService] NPC", err)
				end
			end
		end
	end)
	Remotes.Get("KartShop").OnServerInvoke = function(player, action, id)
		if type(action) ~= "string" then
			return false
		end
		return shop(player, action, id)
	end
	Remotes.Get("KartGo").OnServerInvoke = function(player)
		local track = driverTrack[player]
		local session = track and track.session
		if not session or session.mode ~= "race" or session.state ~= "lobby" then
			return false
		end
		local count = 0
		for _ in pairs(track.racers) do
			count = count + 1
		end
		if count < 2 then
			return false
		end
		startRace(track)
		return true
	end
	Players.PlayerRemoving:Connect(function(player)
		local track = driverTrack[player]
		if track then
			removeRacer(track, player, false)
		end
	end)
end

return KartService
