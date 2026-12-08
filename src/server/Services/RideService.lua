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
local ModelFactory = require(Shared.ModelFactory)
local Remotes = require(Shared.Remotes)

local RideService = {}

local Services
local running = {} -- [ride] = true
local playerRide = {} -- [player] = ride

local function clamp01(v)
	return math.clamp(v, 0, 1)
end

local function ramp(ride)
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
	local post = ride.model:FindFirstChild("EntrancePost")
	local pos = post and post.Position or ride.base.Position
	local outward = ride.base:VectorToWorldSpace(Vector3.new(0, 0, 1))
	return CFrame.new(pos + outward * 3.5 + Vector3.new(0, 3, 0))
end

local function releaseRider(ride, humanoid, teleport)
	local info = ride.riders[humanoid]
	if not info then
		return
	end
	ride.riders[humanoid] = nil
	ride.reserved[info.seat] = nil
	if humanoid.Parent then
		humanoid.Sit = false
		local weld = info.seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		if info.player then
			lockJump(humanoid, false)
			playerRide[info.player] = nil
			Remotes.Get("RideState"):FireClient(info.player, false)
			if teleport and humanoid.Parent then
				humanoid.Parent:PivotTo(RideService.ExitCFrame(ride))
			end
		end
	end
end

-- Setzt einen Humanoid auf einen freien Sitz. player = nil für NPCs.
function RideService.TryBoard(ride, humanoid, player)
	if not ride.alive then
		return false, "ride_closed"
	end
	if ride.state ~= "idle" and ride.state ~= "boarding" then
		return false, "ride_running"
	end
	local seat = freeSeat(ride)
	if not seat then
		return false, "ride_full"
	end
	ride.reserved[seat] = true
	ride.riders[humanoid] = { seat = seat, player = player }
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
	return ride.riders[humanoid] ~= nil
end

function RideService.PlayerBoard(player, ride)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or playerRide[player] then
		return
	end
	if ride.state ~= "idle" and ride.state ~= "boarding" then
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
		price = ride.entry.data.ticket or ride.def.ticket
	end
	if price > 0 then
		if not Services.EconomyService.TrySpend(player, price) then
			Services.EconomyService.Notify(player, "msg_not_enough_coins")
			return
		end
	end
	local ok, reason = RideService.TryBoard(ride, humanoid, player)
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
	Services.EconomyService.Notify(player, "ride_boarding")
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
	running[ride] = true
end

local function endRun(ride)
	running[ride] = nil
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

local function cycle(ride)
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
			if ride.entry.data.id == "WoodenCoaster" then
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
					for humanoid, info in pairs(ride.riders) do
						if info.seat == d and ride.state ~= "idle" then
							-- Fahrgast hat den Sitz verlassen
							releaseRider(ride, humanoid, false)
						end
					end
				end
			end)
		end
	end
	if ride.animator and ride.animator.setup then
		ride.animator.setup(ride)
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
			RideService.PlayerBoard(player, ride)
		end)
		ride.prompt = prompt
		RideService.RefreshPrompt(ride)
	end

	task.spawn(cycle, ride)
	return ride
end

function RideService.RefreshPrompt(ride)
	if ride.prompt then
		ride.prompt:SetAttribute("Ticket", ride.entry.data.ticket or ride.def.ticket)
	end
end

function RideService.Unregister(ride)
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
end

return RideService
