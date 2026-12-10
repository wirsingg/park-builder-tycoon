--[[
	Kartbahn (Client).

	Sitzt der Spieler im Kart (VehicleSeat "Seat" in einem Modell mit Attribut Kart) und das Kart ist
	nicht gesperrt (Attribut Locked), fährt dieser Client das Kart:
	- Gas/Bremse/Lenken kommen vom VehicleSeat (WASD, Pfeiltasten, Handy-Joystick, Gamepad).
	- Tuning-Werte stehen als Attribute am Kart: TopSpeed, Accel, Grip.
	- Der Client besitzt die Physik (Network Owner) und setzt nur KartVelocity (Plane) und KartAlign.
	Außerdem: Motorgeräusch aller Karts passend zur Geschwindigkeit (wenn der Sound vorhanden ist).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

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
	task.spawn(function()
		while true do
			pcall(engineSounds)
			task.wait(0.2)
		end
	end)
end

return KartController
