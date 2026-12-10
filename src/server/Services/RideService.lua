--[[
	Fahrgeschäfte: Einsteigen (Spieler & NPCs), Fahrtzyklus (Einsteigen -> Fahrt -> Aussteigen)
	und die Animationen.
	- Karussell, Teetassen, Riesenrad, Inferno Drop, Holzachterbahn: Pfad-/CFrame-Animation
	- Autoscooter: echte Physik mit VehicleSeat (Spieler steuern selbst)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local CoasterTrack = require(Shared.CoasterTrack)
local SlideTrack = require(Shared.SlideTrack)
local FlumeTrack = require(Shared.FlumeTrack)
local ModelFactory = require(Shared.ModelFactory)
local Remotes = require(Shared.Remotes)
local Audio = require(Shared.Audio)

local RideService = {}

local Services
local running = {} -- [ride] = true
local playerRide = {} -- [player] = ride

local function clamp01(v)
	return math.clamp(v, 0, 1)
end

local function ramp(ride)
	if ride.def.continuous then
		return clamp01(ride.t / 3) -- läuft durch, solange jemand fährt
	end
	local duration = ride.def.duration
	return clamp01(ride.t / 3) * clamp01((duration - ride.t) / 3)
end

local function smooth(a)
	a = clamp01(a)
	return a * a * (3 - 2 * a)
end

-- Unter-Modelle mit ihrem Versatz zur Basis erfassen
local function capture(ride, name)
	local m = ride.model:FindFirstChild(name)
	if not m then
		return nil
	end
	return { model = m, off = ride.base:ToObjectSpace(m:GetPivot()) }
end

local function captureNumbered(ride, prefix)
	local list = {}
	local i = 1
	while true do
		local rec = capture(ride, prefix .. i)
		if not rec then
			break
		end
		rec.index = i
		rec.angle = rec.model:GetAttribute("Angle") or 0
		table.insert(list, rec)
		i = i + 1
	end
	return list
end

---------------------------------------------------------------------------
-- Animationen
---------------------------------------------------------------------------
local Animators = {}

Animators.Carousel = {
	setup = function(ride)
		ride.anim.rotor = capture(ride, "Rotor")
		ride.anim.horses = captureNumbered(ride, "Horse")
		ride.anim.theta = 0
	end,
	update = function(ride, dt)
		local a = ride.anim
		a.theta = a.theta + 1.1 * ramp(ride) * dt
		local rot = CFrame.Angles(0, a.theta, 0)
		a.rotor.model:PivotTo(ride.base * rot * a.rotor.off)
		for _, horse in ipairs(a.horses) do
			local bob = math.sin(ride.t * 3 + horse.index * 1.3) * 0.6 * ramp(ride)
			horse.model:PivotTo(ride.base * rot * horse.off * CFrame.new(0, bob, 0))
		end
	end,
}

Animators.Teacups = {
	setup = function(ride)
		ride.anim.platform = capture(ride, "Platform")
		ride.anim.cups = captureNumbered(ride, "Cup")
		ride.anim.theta = 0
		ride.anim.phi = 0
	end,
	update = function(ride, dt)
		local a = ride.anim
		local r = ramp(ride)
		a.theta = a.theta + 0.7 * r * dt
		a.phi = a.phi + 2.4 * r * dt
		local rot = CFrame.Angles(0, a.theta, 0)
		a.platform.model:PivotTo(ride.base * rot * a.platform.off)
		for _, cup in ipairs(a.cups) do
			local dir = (cup.index % 2 == 0) and 1 or -1
			cup.model:PivotTo(ride.base * rot * cup.off * CFrame.Angles(0, a.phi * dir, 0))
		end
	end,
}

Animators.FerrisWheel = {
	setup = function(ride)
		ride.anim.wheel = capture(ride, "Wheel")
		ride.anim.gondolas = captureNumbered(ride, "Gondola")
		ride.anim.theta = 0
	end,
	update = function(ride, dt)
		local a = ride.anim
		a.theta = a.theta + 0.2 * ramp(ride) * dt
		a.wheel.model:PivotTo(ride.base * a.wheel.off * CFrame.Angles(0, 0, a.theta))
		local hub = ModelFactory.FerrisHub
		local radius = ModelFactory.FerrisRadius
		for _, g in ipairs(a.gondolas) do
			local angle = g.angle + a.theta
			local pos = hub + Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, 0)
			local sway = math.sin(ride.t * 1.5 + g.index) * 0.04 * ramp(ride)
			g.model:PivotTo(ride.base * CFrame.new(pos) * CFrame.Angles(0, 0, sway))
		end
	end,
}

Animators.InfernoDrop = {
	setup = function(ride)
		ride.anim.car = capture(ride, "Car")
	end,
	update = function(ride)
		local t = ride.t
		local top = 32
		local h
		if t < 2 then
			h = 0
		elseif t < 10 then
			h = smooth((t - 2) / 8) * top
		elseif t < 13 then
			h = top + math.sin((t - 10) * 6) * 0.15
		elseif t < 14.4 then
			local a = (t - 13) / 1.4
			h = top - (a * a) * (top - 5)
		elseif t < 16.5 then
			local a = (t - 14.4) / 2.1
			h = 5 * (1 - smooth(a)) + math.sin(a * math.pi * 2) * 0.6 * (1 - a)
		else
			h = 0
		end
		local a = ride.anim
		a.car.model:PivotTo(ride.base * a.car.off * CFrame.new(0, h, 0))
	end,
}

-- Himmels-Kettenkarussell (Special): Träger fährt am Turm hoch und dreht sich,
-- die Gondeln an den Ketten schwingen mit der Geschwindigkeit nach außen
local CHAIN_LIFT = 14
local CHAIN_MAX_SWING = math.rad(35)
Animators.ChainTower = {
	setup = function(ride)
		ride.anim.carrier = capture(ride, "Carrier")
		ride.anim.swings = captureNumbered(ride, "Swing")
		ride.anim.theta = 0
	end,
	update = function(ride, dt)
		local a = ride.anim
		local t, duration = ride.t, ride.def.duration
		local lift
		if t < 2 then
			lift = 0
		elseif t < 9 then
			lift = smooth((t - 2) / 7) * CHAIN_LIFT
		elseif t < duration - 6 then
			lift = CHAIN_LIFT
		else
			lift = CHAIN_LIFT * (1 - smooth((t - (duration - 6)) / 5))
		end
		local speed = ramp(ride)
		a.theta = a.theta - 1.15 * speed * dt
		local frame = ride.base * CFrame.new(0, lift, 0) * CFrame.Angles(0, a.theta, 0)
		if a.carrier then
			a.carrier.model:PivotTo(frame * a.carrier.off)
		end
		local phi = CHAIN_MAX_SWING * speed ^ 1.5
		for _, sw in ipairs(a.swings) do
			local wobble = math.sin(t * 2.2 + sw.index) * math.rad(2.5) * speed
			sw.model:PivotTo(frame * sw.off * CFrame.Angles(0, 0, -(phi + wobble)))
		end
	end,
}

-- Schaukelschiff: Boot pendelt um die Achse, Ausschlag wächst bis 60° und klingt wieder ab
Animators.SwingShip = {
	setup = function(ride)
		ride.anim.boat = capture(ride, "Boat")
	end,
	update = function(ride)
		local a = ride.anim
		if not a.boat then
			return
		end
		local t, duration = ride.t, ride.def.duration
		local amp = math.rad(60) * clamp01((t - 1) / 10) * clamp01((duration - t) / 8)
		local angle = amp * math.sin((t - 1) * math.pi * 2 / 4.4)
		a.boat.model:PivotTo(ride.base * a.boat.off * CFrame.Angles(angle, 0, 0))
	end,
}

-- Frosch-Hüpfturm: Sitzring hüpft am Mast hoch und wieder runter
Animators.JumpTower = {
	setup = function(ride)
		ride.anim.ring = capture(ride, "Ring")
	end,
	update = function(ride)
		local a = ride.anim
		if not a.ring then
			return
		end
		local t, duration = ride.t, ride.def.duration
		local h
		if t < 1.5 then
			h = 0
		elseif t < 5 then
			-- in drei kleinen Sprüngen nach oben
			local p = (t - 1.5) / 3.5
			h = 9 * p + math.abs(math.sin(p * math.pi * 3)) * 1.2
		elseif t < duration - 3 then
			-- oben auf und ab hüpfen
			h = 9 - math.abs(math.sin((t - 5) * 2.6)) * 3.2
		else
			h = 9 * (1 - smooth((t - (duration - 3)) / 2.5))
		end
		a.ring.model:PivotTo(ride.base * a.ring.off * CFrame.new(0, h, 0))
	end,
}

local TRAIN_SPACING = 4.2
local COASTER_LAPS = 2

local function placeTrain(ride, s)
	local a = ride.anim
	for _, car in ipairs(a.cars) do
		local d = s - (car.index - 1) * TRAIN_SPACING
		local pos, dir = CoasterTrack.At(d)
		local cf = CFrame.lookAt(pos, pos + dir) * CFrame.new(0, 1.2, 0)
		car.model:PivotTo(ride.base * cf)
	end
end

-- Wildwasserbahn: Boote fahren eine Runde durch den Kanal, Platsch nach der Abfahrt
local function placeBoats(ride, s)
	for _, boat in ipairs(ride.anim.boats) do
		local d = s - (boat.index - 1) * FlumeTrack.BOAT_SPACING
		boat.model:PivotTo(ride.base * FlumeTrack.CFrameAt(d))
	end
end

Animators.LogFlume = {
	setup = function(ride)
		ride.anim.boats = captureNumbered(ride, "Boat")
		ride.anim.s = 0
		ride.anim.splashed = false
		placeBoats(ride, 0)
	end,
	start = function(ride)
		ride.anim.s = 0
		ride.anim.splashed = false
	end,
	update = function(ride, dt)
		local a = ride.anim
		local length = FlumeTrack.Length()
		local v = FlumeTrack.Speed(a.s)
		if ride.t < 2 then
			v = v * (0.3 + 0.35 * ride.t)
		end
		local left = length - a.s
		if left < 10 then
			v = math.max(1.5, math.min(v, left * 0.8))
		end
		a.s = a.s + v * dt
		-- Platsch, wenn das erste Boot unten ankommt
		local _, _, seg = FlumeTrack.At(a.s)
		if not a.splashed and seg == FlumeTrack.SPLASH_INDEX then
			a.splashed = true
			local sp = ride.model:FindFirstChild("SplashPoint")
			local emitter = sp and sp:FindFirstChild("Splash")
			if emitter then
				emitter:Emit(60)
			end
			Audio.PlayAt("splash", sp or ride.model.PrimaryPart)
			Audio.PlayAt("scream_coaster2", sp or ride.model.PrimaryPart, 0.6)
		end
		if a.s >= length or ride.t > ride.def.duration * 2 then
			a.s = 0
			ride.finished = true
		end
		placeBoats(ride, a.s)
	end,
	stop = function(ride)
		placeBoats(ride, 0)
	end,
}

Animators.WoodenCoaster = {
	setup = function(ride)
		ride.anim.cars = captureNumbered(ride, "Car")
		for _, car in ipairs(ride.anim.cars) do
			for _, p in ipairs(car.model:GetDescendants()) do
				if p:IsA("BasePart") and not p:IsA("Seat") then
					p.CanCollide = false
				end
			end
		end
		local track = CoasterTrack.Get()
		ride.anim.s = track.startDist
		placeTrain(ride, track.startDist)
	end,
	update = function(ride, dt)
		local a = ride.anim
		local track = CoasterTrack.Get()
		local target = track.startDist + COASTER_LAPS * track.length
		local v = CoasterTrack.Speed(a.s)
		if ride.t < 2 then
			v = v * (0.3 + 0.35 * ride.t)
		end
		local left = target - a.s
		if left < 16 then
			v = math.max(1.5, math.min(v, left * 0.9))
		end
		a.s = a.s + v * dt
		if a.s >= target or ride.t > ride.def.duration * 2 then
			a.s = track.startDist
			ride.finished = true
		end
		placeTrain(ride, a.s)
	end,
}

Animators.BumperCars = {
	setup = function(ride)
		ride.anim.cars = {}
		local i = 1
		while true do
			local car = ride.model:FindFirstChild("Car" .. i)
			if not car then
				break
			end
			local chassis = car.PrimaryPart
			local attachment = Instance.new("Attachment")
			attachment.Parent = chassis
			local lv = Instance.new("LinearVelocity")
			lv.Attachment0 = attachment
			lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
			lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
			lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
			lv.RelativeTo = Enum.ActuatorRelativeTo.World
			lv.MaxForce = 9000
			lv.Enabled = false
			lv.Parent = chassis
			local av = Instance.new("AngularVelocity")
			av.Attachment0 = attachment
			av.RelativeTo = Enum.ActuatorRelativeTo.World
			av.MaxTorque = 1e6
			av.Enabled = false
			av.Parent = chassis
			table.insert(ride.anim.cars, {
				model = car,
				chassis = chassis,
				seat = car:FindFirstChild("Seat"),
				lv = lv,
				av = av,
				home = ride.base:ToObjectSpace(car:GetPivot()),
				ai = { throttle = 1, steer = 0, untilTime = 0 },
			})
			i = i + 1
		end
	end,
	start = function(ride)
		for _, car in ipairs(ride.anim.cars) do
			for _, p in ipairs(car.model:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Anchored = false
				end
			end
			car.lv.Enabled = true
			car.av.Enabled = true
			pcall(function()
				car.chassis:SetNetworkOwner(nil)
			end)
		end
	end,
	update = function(ride)
		local r = ramp(ride)
		local now = os.clock()
		for _, car in ipairs(ride.anim.cars) do
			local throttle, steer = 0, 0
			local occupant = car.seat and car.seat.Occupant
			if occupant then
				local player = Players:GetPlayerFromCharacter(occupant.Parent)
				if player then
					throttle = car.seat.ThrottleFloat
					steer = car.seat.SteerFloat
				else
					-- NPC fährt zufällig herum
					if now > car.ai.untilTime then
						car.ai.throttle = (math.random() < 0.85) and 1 or -0.6
						car.ai.steer = math.random(-10, 10) / 10
						car.ai.untilTime = now + 0.8 + math.random() * 1.5
					end
					throttle, steer = car.ai.throttle, car.ai.steer
				end
			end
			local forward = car.chassis.CFrame.LookVector
			local velocity = forward * throttle * 18 * r
			car.lv.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
			car.av.AngularVelocity = Vector3.new(0, -steer * 2.6 * r, 0)
		end
	end,
	stop = function(ride)
		for _, car in ipairs(ride.anim.cars) do
			car.lv.Enabled = false
			car.av.Enabled = false
			for _, p in ipairs(car.model:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Anchored = true
					p.AssemblyLinearVelocity = Vector3.zero
					p.AssemblyAngularVelocity = Vector3.zero
				end
			end
			car.model:PivotTo(ride.base * car.home)
		end
	end,
}

---------------------------------------------------------------------------
-- Fahrgäste
---------------------------------------------------------------------------
local function riderCount(ride)
	local n = 0
	for _ in pairs(ride.riders) do
		n = n + 1
	end
	return n
end

local function freeSeat(ride)
	for _, seat in ipairs(ride.seats) do
		if seat.Occupant == nil and not ride.reserved[seat] then
			return seat
		end
	end
	return nil
end

local function lockJump(humanoid, lock)
	if lock then
		if humanoid:GetAttribute("OrigJumpPower") == nil then
			humanoid:SetAttribute("OrigJumpPower", humanoid.JumpPower)
			humanoid:SetAttribute("OrigJumpHeight", humanoid.JumpHeight)
		end
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	else
		local jp = humanoid:GetAttribute("OrigJumpPower")
		if jp then
			humanoid.JumpPower = jp
			humanoid.JumpHeight = humanoid:GetAttribute("OrigJumpHeight")
			humanoid:SetAttribute("OrigJumpPower", nil)
			humanoid:SetAttribute("OrigJumpHeight", nil)
		end
	end
end

function RideService.ExitCFrame(ride)
	local outward = ride.base:VectorToWorldSpace(Vector3.new(0, 0, 1))
	local post = ride.model:FindFirstChild("EntrancePost")
	local pos
	if post then
		pos = post.Position + outward * 3.5
	else
		local size = ride.model:GetExtentsSize()
		pos = (ride.base * CFrame.new(0, 0, size.Z / 2 + 3)).Position
	end
	-- Blick zum Fahrgeschäft, auf Bodenhöhe + etwas Luft
	return CFrame.lookAt(Vector3.new(pos.X, ride.base.Position.Y + 3.5, pos.Z), Vector3.new(ride.base.Position.X, ride.base.Position.Y + 3.5, ride.base.Position.Z))
end

local function releaseRider(ride, humanoid, teleport)
	local info = ride.riders[humanoid]
	if not info then
		return
	end
	ride.riders[humanoid] = nil
	ride.reserved[info.seat] = nil
	if ride.onRelease then
		ride.onRelease(ride, humanoid, info)
	end
	-- Sitz kurz sperren, damit man nicht sofort wieder hineingezogen wird
	local seat = info.seat
	seat.Disabled = true
	task.delay(1.5, function()
		if seat.Parent then
			seat.Disabled = false
		end
	end)
	if humanoid.Parent then
		humanoid.Sit = false
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		if info.player then
			lockJump(humanoid, false)
			playerRide[info.player] = nil
			-- Immer sicher vor dem Fahrgeschäft absetzen (auch beim Abspringen mittendrin)
			local exitCF = info.exitCFrame or RideService.ExitCFrame(ride)
			Remotes.Get("RideState"):FireClient(info.player, false, nil, exitCF)
			local character = humanoid.Parent
			task.defer(function()
				if character.Parent then
					character:PivotTo(exitCF)
				end
			end)
		end
	end
end

-- Setzt einen Humanoid auf einen freien Sitz. player = nil für NPCs.
function RideService.TryBoard(ride, humanoid, player, mode)
	if ride.kart then
		-- Kartbahn: nur NPC-Gäste kommen hier an (Spieler nutzen die Eingangs-Knöpfe)
		return Services.KartService.NpcBoard(ride, humanoid)
	end
	if not ride.alive then
		return false, "ride_closed"
	end
	if ride.state ~= "idle" and ride.state ~= "boarding" and not ride.def.continuous and not ride.def.lanes then
		return false, "ride_running"
	end
	local seat = freeSeat(ride)
	if not seat then
		return false, "ride_full"
	end
	ride.reserved[seat] = true
	ride.riders[humanoid] = {
		seat = seat,
		player = player,
		-- Dauerbetrieb (Autoscooter): jeder Fahrgast hat seine eigene Fahrzeit
		untilClock = ride.def.continuous and (os.clock() + Config.CONTINUOUS_RIDE_SECONDS) or nil,
	}
	if ride.state == "running" and player then
		lockJump(humanoid, true)
	end
	if ride.def.lanes then
		RideService.SlideBoarded(ride, humanoid, player, mode)
	end
	if humanoid.Sit then
		humanoid.Sit = false
		task.wait()
	end
	seat:Sit(humanoid)
	if player then
		playerRide[player] = ride
		Remotes.Get("RideState"):FireClient(player, true, ride.entry.data.id)
	end
	return true
end

function RideService.IsRiding(ride, humanoid)
	if ride.kart then
		return Services.KartService.NpcRiding(ride, humanoid)
	end
	return ride.riders[humanoid] ~= nil
end

function RideService.PlayerBoard(player, ride, mode)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or playerRide[player] then
		return
	end
	if ride.state ~= "idle" and ride.state ~= "boarding" and not ride.def.continuous and not ride.def.lanes then
		Services.EconomyService.Notify(player, "ride_running")
		return
	end
	if not freeSeat(ride) then
		Services.EconomyService.Notify(player, "ride_full")
		return
	end
	local plot = ride.plot
	local price = 0
	if plot.ownerUserId ~= player.UserId then
		price = Catalog.PriceOf(ride.entry.data)
	end
	if price > 0 then
		if not Services.EconomyService.TrySpend(player, price) then
			Services.EconomyService.Notify(player, "msg_not_enough_coins")
			return
		end
	end
	local ok, reason = RideService.TryBoard(ride, humanoid, player, mode)
	if not ok then
		if price > 0 then
			Services.EconomyService.AddCoins(player, price) -- Ticket zurück
		end
		Services.EconomyService.Notify(player, reason)
		return
	end
	if price > 0 then
		Services.EconomyService.CreditOwner(plot, price, true)
		Services.EconomyService.Notify(player, "paid_ticket", price)
	end
	if ride.def.continuous then
		Services.EconomyService.Notify(player, "ride_continuous", Config.CONTINUOUS_RIDE_SECONDS)
	elseif ride.def.lanes then
		Services.EconomyService.Notify(player, (mode == "party") and "slide_party_joined" or "slide_solo")
	else
		Services.EconomyService.Notify(player, "ride_boarding")
	end
end


---------------------------------------------------------------------------
-- Geräusche der Fahrgeschäfte
---------------------------------------------------------------------------
local RIDE_SOUNDS = {
	-- loops: Dauergeräusche während der Fahrt (at = Unter-Modell, an dem der Sound hängt)
	Carousel = { start = "ride_bell", stop = "ride_brake", loops = { { "loop_carousel" }, { "music_carousel" } } },
	Teacups = { start = "ride_bell", stop = "ride_brake", loops = { { "loop_teacups" }, { "music_teacups" } } },
	FerrisWheel = { start = "ride_bell", loops = { { "loop_ferris", "Wheel" }, { "music_ferris" } } },
	BumperCars = { start = "ride_horn", stop = "ride_brake", loops = { { "loop_bumper" } } },
	WoodenCoaster = { start = "ride_horn", stop = "ride_brake", loops = {} },
	InfernoDrop = { start = "ride_bell", loops = {}, ambient = { "loop_lava" } },
	LogFlume = { start = "ride_bell", loops = {}, ambient = { "loop_water" } },
	WaterSlide = { loops = {}, ambient = { "loop_water" } },
	ChainTower = { start = "ride_bell", stop = "ride_brake", loops = { { "loop_carousel", "Carrier" }, { "music_carousel" } } },
	SwingShip = { start = "ride_horn", stop = "ride_brake", loops = { { "loop_ferris", "Boat" } } },
	JumpTower = { start = "ride_bell", stop = "ride_brake", loops = { { "music_teacups" } } },
}

local function soundAnchor(ride, subName)
	if subName then
		local sub = ride.model:FindFirstChild(subName)
		if sub and sub:IsA("Model") and sub.PrimaryPart then
			return sub.PrimaryPart
		end
	end
	return ride.model.PrimaryPart
end

local function setupSounds(ride)
	local cfg = RIDE_SOUNDS[ride.def.rideType]
	local snd = { loops = {}, cfg = cfg, nextScream = 0 }
	ride.sounds = snd
	if not cfg then
		return
	end
	for _, spec in ipairs(cfg.loops) do
		local s = Audio.Loop(spec[1], soundAnchor(ride, spec[2]))
		if s then
			table.insert(snd.loops, s)
		end
	end
	for _, key in ipairs(cfg.ambient or {}) do
		Audio.SetPlaying(Audio.Loop(key, ride.model.PrimaryPart), true)
	end
	if ride.def.rideType == "WoodenCoaster" then
		local car = soundAnchor(ride, "Car1")
		snd.chain = Audio.Loop("loop_coaster_chain", car)
		snd.roll = Audio.Loop("loop_coaster_roll", car)
		snd.car = car
	elseif ride.def.rideType == "InfernoDrop" then
		local car = soundAnchor(ride, "Car")
		snd.lift = Audio.Loop("loop_drop_lift", car)
		snd.car = car
	elseif ride.def.rideType == "BumperCars" then
		-- Rums, wenn zwei Wagen zusammenstoßen
		local lastBump = 0
		for _, car in ipairs(ride.anim.cars or {}) do
			car.chassis.Touched:Connect(function(other)
				if ride.state ~= "running" then
					return
				end
				local otherCar = other:FindFirstAncestorWhichIsA("Model")
				if otherCar and otherCar ~= car.model and otherCar.Parent == ride.model and string.sub(otherCar.Name, 1, 3) == "Car" then
					local now = os.clock()
					local speed = car.chassis.AssemblyLinearVelocity.Magnitude
					if now - lastBump > 0.25 and speed > 6 then
						lastBump = now
						Audio.PlayAt("bump", car.chassis, math.clamp(speed / 18, 0.4, 1))
					end
				end
			end)
		end
	end
end

local function soundsStart(ride)
	local snd = ride.sounds
	if not snd or not snd.cfg then
		return
	end
	if snd.cfg.start then
		Audio.PlayAt(snd.cfg.start, ride.model:FindFirstChild("EntrancePost") or ride.model.PrimaryPart)
	end
	for _, s in ipairs(snd.loops) do
		Audio.SetPlaying(s, true)
	end
	snd.phase = nil
end

local function soundsStop(ride)
	local snd = ride.sounds
	if not snd or not snd.cfg then
		return
	end
	for _, s in ipairs(snd.loops) do
		Audio.SetPlaying(s, false)
	end
	Audio.SetPlaying(snd.chain, false)
	Audio.SetPlaying(snd.roll, false)
	Audio.SetPlaying(snd.lift, false)
	if snd.cfg.stop then
		Audio.PlayAt(snd.cfg.stop, ride.model.PrimaryPart)
	end
end

-- Jede Frame: Achterbahn-Kette/Rollen/Schreie, Freifall-Turm
local function soundsUpdate(ride)
	local snd = ride.sounds
	if not snd then
		return
	end
	local rideType = ride.def.rideType
	if rideType == "WoodenCoaster" and ride.anim.s then
		local _, dir, sample = CoasterTrack.At(ride.anim.s)
		local onLift = sample and sample.lift
		Audio.SetPlaying(snd.chain, onLift == true)
		Audio.SetPlaying(snd.roll, not onLift)
		if snd.roll then
			local v = CoasterTrack.Speed(ride.anim.s)
			snd.roll.Volume = math.clamp(v / 40, 0.15, 1) * 0.6
			snd.roll.PlaybackSpeed = 0.85 + math.clamp(v / 60, 0, 0.5)
		end
		-- Schreie in steilen Abfahrten
		if dir.Y < -0.4 and ride.t > snd.nextScream then
			snd.nextScream = ride.t + 4
			Audio.PlayAt((math.random() < 0.5) and "scream_coaster" or "scream_coaster2", snd.car)
			Audio.PlayAt("ride_whoosh", snd.car, 0.7)
		end
	elseif rideType == "InfernoDrop" then
		local t = ride.t
		local phase = (t >= 2 and t < 10) and "lift" or (t >= 13 and t < 14.4) and "fall" or (t >= 14.4 and t < 16.5) and "brake" or "idle"
		if phase ~= snd.phase then
			Audio.SetPlaying(snd.lift, phase == "lift")
			if phase == "fall" then
				Audio.PlayAt("drop_release", snd.car)
				Audio.PlayAt("scream_drop", snd.car)
			elseif phase == "brake" then
				Audio.PlayAt("ride_brake", snd.car)
			end
			snd.phase = phase
		end
	end
end

---------------------------------------------------------------------------
-- Fahrtzyklus
---------------------------------------------------------------------------
local function startRun(ride)
	ride.state = "running"
	ride.t = 0
	ride.finished = false
	for humanoid, info in pairs(ride.riders) do
		if info.player then
			lockJump(humanoid, true)
		end
	end
	if ride.animator.start then
		ride.animator.start(ride)
	end
	soundsStart(ride)
	running[ride] = true
end

local function endRun(ride)
	running[ride] = nil
	soundsStop(ride)
	if ride.animator.stop then
		ride.animator.stop(ride)
	end
	local list = {}
	for humanoid in pairs(ride.riders) do
		table.insert(list, humanoid)
	end
	for _, humanoid in ipairs(list) do
		releaseRider(ride, humanoid, true)
	end
	ride.state = "idle"
end

-- Dauerbetrieb: einsteigen jederzeit, jeder fährt seine eigene Zeit
local function cycleContinuous(ride)
	while ride.alive do
		if ride.state == "idle" then
			if riderCount(ride) > 0 then
				ride.state = "boarding"
				ride.boardUntil = os.clock() + 2
			end
		elseif ride.state == "boarding" then
			if riderCount(ride) == 0 then
				ride.state = "idle"
			elseif os.clock() >= ride.boardUntil then
				startRun(ride)
			end
		elseif ride.state == "running" then
			local now = os.clock()
			local expired = {}
			for humanoid, info in pairs(ride.riders) do
				if info.untilClock and now >= info.untilClock then
					table.insert(expired, { humanoid = humanoid, player = info.player })
				end
			end
			for _, e in ipairs(expired) do
				releaseRider(ride, e.humanoid, true)
				if e.player then
					Services.EconomyService.Notify(e.player, "ride_time_up")
				end
			end
			if riderCount(ride) == 0 then
				endRun(ride)
			end
		end
		task.wait(0.25)
	end
end

---------------------------------------------------------------------------
-- Rutschen (Riesenrutsche, Wasserrutsche): mehrere Bahnen, einzeln (Start nach 1,5 Sek.) oder als Gruppe (Party)
---------------------------------------------------------------------------
local function slideSetup(ride)
	ride.lanes = {}
	ride.laneBySeat = {}
	for i = 1, SlideTrack.Config(ride.def.rideType).lanes do
		local mat = ride.model:FindFirstChild("Mat" .. i)
		local seat = mat and mat:FindFirstChildWhichIsA("Seat", true)
		if mat and seat then
			local lane = { index = i, mat = mat, seat = seat, home = ride.base:ToObjectSpace(mat:GetPivot()) }
			ride.lanes[i] = lane
			ride.laneBySeat[seat] = lane
		end
	end
	-- Anzeige über dem Start: Gruppe x/5 und Countdown
	local sign = ride.model:FindFirstChild("Sign") or ride.model.PrimaryPart
	local bb = Instance.new("BillboardGui")
	bb.Name = "PartyBoard"
	bb.Size = UDim2.new(8, 0, 2, 0)
	bb.StudsOffset = Vector3.new(0, -3.5, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 90
	bb.Enabled = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundColor3 = Color3.fromRGB(255, 110, 170)
	label.BackgroundTransparency = 0.1
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = label
	bb.Parent = sign
	ride.partyBoard = bb
	-- Wer vorzeitig aussteigt, gibt seine Bahn frei
	ride.onRelease = function(r, humanoid, info)
		local lane = r.laneBySeat[info.seat]
		if not lane then
			return
		end
		if r.party then
			r.party.members[humanoid] = nil
		end
		if lane.state ~= "slide" or lane.humanoid == humanoid then
			lane.state = nil
			lane.humanoid = nil
			lane.mat:PivotTo(r.base * lane.home)
		end
	end
end

local function partySize(party)
	local n = 0
	for _ in pairs(party.members) do
		n = n + 1
	end
	return n
end

local function startLane(ride, lane)
	lane.state = "slide"
	lane.t = 0
	lane.splashed = false
	Audio.PlayAt("ride_whoosh", lane.mat.PrimaryPart, 0.8)
end

function RideService.SlideBoarded(ride, humanoid, player, mode)
	local info = ride.riders[humanoid]
	local lane = info and ride.laneBySeat[info.seat]
	if not lane then
		return
	end
	lane.humanoid = humanoid
	-- Ausstieg unten am Ende der eigenen Bahn
	local cfg = SlideTrack.Config(ride.def.rideType)
	local bottom = ride.base * CFrame.new(SlideTrack.LaneX(lane.index, ride.def.rideType), 3.5, (cfg.poolZ or cfg.zBottom) + 6)
	info.exitCFrame = CFrame.lookAt(bottom.Position, bottom.Position + ride.base.LookVector * -1)
	if not player and mode == nil then
		-- NPCs: gern einer Gruppe anschließen, manchmal selbst eine starten
		if ride.party then
			mode = (math.random() < 0.7) and "party" or "solo"
		else
			mode = (math.random() < 0.25) and "party" or "solo"
		end
	end
	if player then
		lockJump(humanoid, true)
	end
	if mode == "party" then
		if not ride.party then
			ride.party = { members = {}, deadline = os.clock() + Config.SLIDE_PARTY_SECONDS, go = false }
		end
		ride.party.members[humanoid] = lane
		lane.state = "party"
		if player then
			Remotes.Get("RideState"):FireClient(player, true, ride.entry.data.id, "party")
		end
	else
		lane.state = "wait"
		lane.startAt = os.clock() + Config.SLIDE_SOLO_DELAY
	end
end

function RideService.SlideGo(player)
	local ride = playerRide[player]
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if ride and ride.party and humanoid and ride.party.members[humanoid] then
		ride.party.go = true
		return true
	end
	return false
end

local function cycleSlide(ride)
	slideSetup(ride)
	while ride.alive do
		local dt = RunService.Heartbeat:Wait()
		local now = os.clock()
		local party = ride.party
		if party then
			local size = partySize(party)
			if size == 0 then
				ride.party = nil
			elseif party.go or now >= party.deadline or freeSeat(ride) == nil then
				-- Alle zusammen los!
				for _, lane in pairs(party.members) do
					startLane(ride, lane)
				end
				if size >= 3 then
					Audio.PlayAt("scream_coaster2", ride.model:FindFirstChild("Sign") or ride.model.PrimaryPart, 0.7)
				end
				ride.party = nil
			end
		end
		if ride.partyBoard then
			local p = ride.party
			ride.partyBoard.Enabled = p ~= nil
			if p then
				ride.partyBoard.TextLabel.Text = string.format("🎉 %d/%d  ⏱ %d", partySize(p), SlideTrack.Config(ride.def.rideType).lanes, math.max(0, math.ceil(p.deadline - now)))
			end
		end
		for _, lane in pairs(ride.lanes) do
			if lane.state == "wait" and now >= lane.startAt then
				startLane(ride, lane)
			elseif lane.state == "slide" then
				lane.t = lane.t + dt
				local kind = ride.def.rideType
				local u = SlideTrack.Progress(lane.t, kind)
				lane.mat:PivotTo(ride.base * SlideTrack.CFrameAt(lane.index, u, kind))
				if kind == "WaterSlide" and not lane.splashed and u > 0.97 then
					lane.splashed = true
					Audio.PlayAt("splash", lane.mat.PrimaryPart)
					local splash = ride.model:FindFirstChild("Splash", true)
					if splash and splash:IsA("ParticleEmitter") then
						splash:Emit(40)
					end
				end
				if lane.t >= SlideTrack.Seconds(kind) then
					local humanoid = lane.humanoid
					lane.state = "done"
					if humanoid and ride.riders[humanoid] then
						releaseRider(ride, humanoid, true)
					end
					lane.state = nil
					lane.humanoid = nil
					lane.mat:PivotTo(ride.base * lane.home)
				end
			end
		end
	end
end

local function cycle(ride)
	if ride.def.lanes then
		return cycleSlide(ride)
	end
	if ride.def.continuous then
		return cycleContinuous(ride)
	end
	while ride.alive do
		if ride.state == "idle" then
			if riderCount(ride) > 0 then
				ride.state = "boarding"
				ride.boardUntil = os.clock() + Config.BOARDING_TIME
			end
		elseif ride.state == "boarding" then
			if riderCount(ride) == 0 then
				ride.state = "idle"
			elseif os.clock() >= ride.boardUntil or freeSeat(ride) == nil then
				startRun(ride)
			end
		elseif ride.state == "running" then
			local done
			if ride.entry.data.id == "WoodenCoaster" or ride.entry.data.id == "LogFlume" then
				done = ride.finished
			else
				done = ride.t >= ride.def.duration
			end
			if done then
				endRun(ride)
			end
		end
		task.wait(0.25)
	end
end

function RideService.Register(plot, entry)
	local def = Catalog.Get(entry.data.id)
	if def.rideType == "Bowling" then
		return Services.BowlingService.Register(plot, entry)
	end
	if def.rideType == "Kart" then
		return Services.KartService.Register(plot, entry)
	end
	local model = entry.model
	local ride = {
		plot = plot,
		entry = entry,
		def = def,
		model = model,
		base = model:GetPivot(),
		seats = {},
		riders = {},
		reserved = {},
		state = "idle",
		t = 0,
		alive = true,
		anim = {},
		animator = Animators[def.rideType],
	}
	for _, d in ipairs(model:GetDescendants()) do
		if (d:IsA("Seat") or d:IsA("VehicleSeat")) and d:GetAttribute("RideSeat") then
			table.insert(ride.seats, d)
			d:GetPropertyChangedSignal("Occupant"):Connect(function()
				if d.Occupant == nil then
					-- kurz warten: beim Einsteigen kann der Sitz kurz leer melden
					task.delay(0.3, function()
						if d.Occupant ~= nil then
							return
						end
						for humanoid, info in pairs(ride.riders) do
							if info.seat == d and info.seated then
								-- Fahrgast hat den Sitz verlassen -> sicher vor dem Eingang absetzen
								releaseRider(ride, humanoid, true)
							end
						end
					end)
				elseif d.Occupant then
					local info = ride.riders[d.Occupant]
					if info and info.seat == d then
						info.seated = true
					end
				end
			end)
		end
	end
	if ride.animator and ride.animator.setup then
		ride.animator.setup(ride)
	end
	local okSounds, soundErr = pcall(setupSounds, ride)
	if not okSounds then
		warn("[RideService] Sounds:", soundErr)
	end

	local post = model:FindFirstChild("EntrancePost")
	if post then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "RidePrompt"
		prompt.ActionText = "🎟️"
		prompt.ObjectText = def.icon .. " " .. def.name.de
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt:SetAttribute("ItemId", entry.data.id)
		prompt:SetAttribute("Owner", plot.ownerUserId)
		prompt.Parent = post
		prompt.Triggered:Connect(function(player)
			RideService.PlayerBoard(player, ride, "solo")
		end)
		ride.prompt = prompt
		if def.lanes then
			-- Zweiter Knopf: gemeinsam als Gruppe rutschen
			local partyPrompt = prompt:Clone()
			partyPrompt.Name = "SlidePartyPrompt"
			partyPrompt.KeyboardKeyCode = Enum.KeyCode.F
			partyPrompt.ActionText = "🎉"
			-- beide Knöpfe übereinander statt aufeinander (wichtig am Handy)
			prompt.UIOffset = Vector2.new(0, -40)
			partyPrompt.UIOffset = Vector2.new(0, 40)
			partyPrompt.Parent = post
			partyPrompt.Triggered:Connect(function(player)
				RideService.PlayerBoard(player, ride, "party")
			end)
			ride.partyPrompt = partyPrompt
		end
		RideService.RefreshPrompt(ride)
	end

	task.spawn(cycle, ride)
	return ride
end

function RideService.RefreshPrompt(ride)
	if ride.bowling then
		Services.BowlingService.RefreshPrice(ride)
		return
	end
	if ride.kart then
		Services.KartService.RefreshPrice(ride)
		return
	end
	if ride.prompt then
		ride.prompt:SetAttribute("Ticket", Catalog.PriceOf(ride.entry.data))
	end
	if ride.partyPrompt then
		ride.partyPrompt:SetAttribute("Ticket", Catalog.PriceOf(ride.entry.data))
	end
end

-- Spieler will aussteigen (E-Taste oder Knopf): jederzeit erlaubt
function RideService.IsPlayerRiding(player)
	return playerRide[player] ~= nil
end

function RideService.PlayerLeave(player)
	if Services.KartService and Services.KartService.IsDriving(player) then
		return Services.KartService.Leave(player)
	end
	local ride = playerRide[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not ride or not humanoid then
		playerRide[player] = nil
		return false
	end
	releaseRider(ride, humanoid, true)
	return true
end

function RideService.Unregister(ride)
	if ride.bowling then
		Services.BowlingService.Unregister(ride)
		return
	end
	if ride.kart then
		Services.KartService.Unregister(ride)
		return
	end
	ride.alive = false
	running[ride] = nil
	local list = {}
	for humanoid in pairs(ride.riders) do
		table.insert(list, humanoid)
	end
	for _, humanoid in ipairs(list) do
		releaseRider(ride, humanoid, true)
	end
end

function RideService.Init(services)
	Services = services
end

function RideService.Start()
	RunService.Heartbeat:Connect(function(dt)
		for ride in pairs(running) do
			if ride.alive and ride.model.Parent then
				ride.t = ride.t + dt
				local ok, err = pcall(ride.animator.update, ride, dt)
				if ok then
					pcall(soundsUpdate, ride)
				end
				if not ok then
					warn("[RideService] Animationsfehler", ride.def.rideType, err)
					running[ride] = nil
					-- Fahrt beenden lassen, damit niemand festsitzt
					ride.t = ride.def.duration
					ride.finished = true
				end
			else
				running[ride] = nil
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		playerRide[player] = nil
	end)
	Remotes.Get("LeaveRide").OnServerInvoke = function(player)
		return RideService.PlayerLeave(player)
	end
	Remotes.Get("SlideGo").OnServerInvoke = function(player)
		return RideService.SlideGo(player)
	end
end

return RideService
