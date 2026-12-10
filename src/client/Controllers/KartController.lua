--[[
	Kartbahn (Client).

	Sitzt der Spieler im Kart (VehicleSeat "Seat" in einem Modell mit Attribut Kart) und das Kart ist
	nicht gesperrt (Attribut Locked), fährt dieser Client das Kart:
	- Gas/Bremse/Lenken kommen vom VehicleSeat (WASD, Pfeiltasten, Handy-Joystick, Gamepad).
	- Tuning-Werte stehen als Attribute am Kart: TopSpeed, Accel, Grip.
	- Der Client besitzt die Physik (Network Owner) und setzt nur KartVelocity (Plane) und KartAlign.
	Außerdem: Motorgeräusch aller Karts passend zur Geschwindigkeit, Räder rollen und Vorderräder lenken
	(für alle Karts in der Nähe, auch NPC-Fahrer: Tempo und Lenkung aus der Bewegung geschätzt).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KartTrack = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KartTrack"))
local WHEELBASE = KartTrack.DIM.WHEEL_Z_REAR - KartTrack.DIM.WHEEL_Z_FRONT

local KartController = {}

local player = Players.LocalPlayer
local Controllers

local REVERSE_SPEED = 10
local BRAKE = 60
local COAST = 12
local TURN_RATE = 2.4 -- rad/s bei voller Lenkung und Grip 1.0

local drive -- { model, seat, chassis, linear, align, yaw, speed }

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function yawOf(cf)
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

function KartController.IsDriving()
	return drive ~= nil
end

function KartController.Speed()
	return drive and math.abs(drive.speed) or 0
end

local function stop()
	drive = nil
end

local function start(seat)
	local model = seat.Parent
	local chassis = model and model.PrimaryPart
	local linear = chassis and chassis:FindFirstChild("KartVelocity")
	local align = chassis and chassis:FindFirstChild("KartAlign")
	if not linear or not align then
		return
	end
	drive = {
		model = model,
		seat = seat,
		chassis = chassis,
		linear = linear,
		align = align,
		yaw = yawOf(chassis.CFrame),
		speed = 0,
	}
end

local function step(dt)
	if not drive then
		return
	end
	local model, chassis = drive.model, drive.chassis
	if not chassis.Parent then
		stop()
		return
	end
	if model:GetAttribute("Locked") or chassis.Anchored then
		-- Startaufstellung / Ziel: stehen bleiben, Richtung vom Server übernehmen
		drive.speed = 0
		drive.yaw = yawOf(chassis.CFrame)
		drive.linear.PlaneVelocity = Vector2.zero
		drive.align.CFrame = CFrame.Angles(0, drive.yaw, 0)
		return
	end
	local top = model:GetAttribute("TopSpeed") or 30
	local accel = model:GetAttribute("Accel") or 16
	local grip = model:GetAttribute("Grip") or 1
	local throttle, steer = drive.seat.ThrottleFloat, drive.seat.SteerFloat
	local speed = drive.speed
	if throttle > 0.05 then
		if speed < 0 then
			speed = math.min(0, speed + BRAKE * dt)
		elseif speed < top * throttle then
			speed = math.min(top * throttle, speed + accel * dt)
		else
			speed = math.max(top * throttle, speed - COAST * dt)
		end
	elseif throttle < -0.05 then
		if speed > 0 then
			speed = math.max(0, speed - BRAKE * dt * -throttle)
		else
			speed = math.max(-REVERSE_SPEED, speed - accel * 0.5 * dt)
		end
	elseif speed > 0 then
		speed = math.max(0, speed - COAST * dt)
	else
		speed = math.min(0, speed + COAST * dt)
	end
	-- An der Bande? Dann nicht weiter "anschieben" (Kart bremst ab statt durchzudrücken)
	local forward = flat(chassis.CFrame.LookVector)
	if forward.Magnitude > 0.1 then
		local actual = chassis.AssemblyLinearVelocity:Dot(forward.Unit)
		if math.abs(speed) > math.abs(actual) + 8 then
			speed = actual + 8 * math.sign(speed)
		end
	end
	drive.speed = speed
	drive.steer = steer
	-- Lenken: bei wenig Tempo weich, bei hohem Tempo etwas weniger (bessere Reifen = mehr Grip)
	local speedFactor = math.clamp(math.abs(speed) / 8, 0, 1) * (1 - math.clamp((math.abs(speed) - 30) / 40, 0, 0.35))
	local dirSign = speed >= 0 and 1 or -1
	drive.yaw = drive.yaw - steer * TURN_RATE * grip * speedFactor * dirSign * dt
	drive.align.CFrame = CFrame.Angles(0, drive.yaw, 0)
	local heading = Vector3.new(-math.sin(drive.yaw), 0, -math.cos(drive.yaw))
	-- In Kurven rutscht das Kart leicht nach außen, gute Reifen halten es besser in der Spur
	local slip = math.clamp(math.abs(steer) * math.abs(speed) / 60, 0, 0.25) / grip
	local current = flat(chassis.AssemblyLinearVelocity)
	local wanted = heading * speed
	local v = wanted:Lerp(current, slip)
	drive.linear.PlaneVelocity = Vector2.new(v.X, v.Z)
end


-- Räder rollen lassen und Vorderräder einlenken (rein optisch, für alle Karts)
local wheelState = {} -- [model] = { motors = { {motor, radius, front, angle} }, lastPos, lastYaw, steer }

local function wheelsOf(model)
	local st = wheelState[model]
	if st then
		return st
	end
	st = { motors = {}, steer = 0 }
	for _, hub in ipairs(model:GetChildren()) do
		local motor = hub:IsA("BasePart") and hub:FindFirstChild("WheelMotor")
		if motor then
			table.insert(st.motors, { motor = motor, radius = hub:GetAttribute("Radius") or KartTrack.DIM.WHEEL_R, front = hub:GetAttribute("Front") == true, angle = 0 })
		end
	end
	wheelState[model] = st
	return st
end

local function animateWheels(dt)
	if dt <= 0 then
		return
	end
	local camera = workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position or Vector3.zero
	for _, model in ipairs(CollectionService:GetTagged("KartVehicle")) do
		local chassis = model.PrimaryPart
		if chassis and (chassis.Position - camPos).Magnitude < 250 then
			local st = wheelsOf(model)
			local cf = chassis.CFrame
			local yaw = yawOf(cf)
			local speed, steer = 0, 0
			if st.lastPos then
				local delta = cf.Position - st.lastPos
				speed = flat(delta):Dot(flat(cf.LookVector)) / dt
				local yawRate = ((yaw - st.lastYaw + math.pi) % (2 * math.pi) - math.pi) / dt
				-- Lenkwinkel aus Drehgeschwindigkeit und Tempo (wie ein echtes Fahrzeug, Radstand ~3.5)
				if math.abs(speed) > 1 then
					steer = math.clamp(-yawRate * WHEELBASE / speed, -1, 1)
				end
			end
			if drive and drive.model == model then
				steer = drive.steer or steer
				speed = drive.speed
			end
			if math.abs(speed) > 80 then
				speed = 0 -- Teleport (Startaufstellung / zurücksetzen)
			end
			st.lastPos, st.lastYaw = cf.Position, yaw
			st.steer = st.steer + (steer - st.steer) * math.min(1, dt * 10)
			for _, w in ipairs(st.motors) do
				w.angle = (w.angle - speed / w.radius * dt) % (2 * math.pi)
				local turn = w.front and CFrame.Angles(0, -st.steer * 0.5, 0) or CFrame.new()
				w.motor.Transform = turn * CFrame.Angles(w.angle, 0, 0)
			end
		end
	end
	for model in pairs(wheelState) do
		if not model.Parent then
			wheelState[model] = nil
		end
	end
end

-- Motorgeräusch aller Karts: Tonhöhe und Lautstärke nach Tempo (dezent)
local function engineSounds()
	for _, sound in ipairs(CollectionService:GetTagged("KartEngine")) do
		if sound:IsA("Sound") then
			local chassis = sound.Parent
			if chassis and chassis:IsA("BasePart") then
				local v = flat(chassis.AssemblyLinearVelocity).Magnitude
				local base = sound:GetAttribute("BaseVolume") or sound.Volume
				sound:SetAttribute("BaseVolume", base)
				sound.PlaybackSpeed = 0.8 + math.clamp(v / 42, 0, 1) * 0.7
				sound.Volume = base * (0.55 + math.clamp(v / 42, 0, 1) * 0.45)
			end
		end
	end
end

local function onCharacter(character)
	stop()
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.Seated:Connect(function(active, seatPart)
		if active and seatPart and seatPart:IsA("VehicleSeat") and seatPart.Parent and seatPart.Parent:GetAttribute("Kart") then
			start(seatPart)
		elseif drive then
			stop()
		end
	end)
	humanoid.Died:Connect(stop)
	-- Schon im Kart (z. B. nach Neuladen)?
	local seatPart = humanoid.SeatPart
	if seatPart and seatPart:IsA("VehicleSeat") and seatPart.Parent and seatPart.Parent:GetAttribute("Kart") then
		start(seatPart)
	end
end

function KartController.Init(controllers)
	Controllers = controllers
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	RunService.Heartbeat:Connect(step)
	RunService.RenderStepped:Connect(function(dt)
		pcall(animateWheels, dt)
	end)
	task.spawn(function()
		while true do
			pcall(engineSounds)
			task.wait(0.2)
		end
	end)
end

return KartController
