--[[
	Autofahren (Client).

	Sitzt der Spieler auf dem Fahrersitz ("DriveSeat") eines Parkplatz-Autos, steuert dieser Client das Auto:
	- Selbst fahren: WASD / Pfeiltasten, Handy-Joystick, Gamepad (Werte kommen vom VehicleSeat).
	- Autopilot: Ziel-Grundstück wählen, das Auto fährt auf der rechten Spur über Zubringer und Ring hin.
	  Lenkt oder gibt der Spieler selbst Gas, ist der Autopilot aus.
	Der Client besitzt die Physik des Autos (Network Owner) und setzt nur DriveVelocity/DriveAlign.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldLayout = require(Shared.WorldLayout)
local Config = require(Shared.Config)

local State = require(script.Parent.State)
local UI = require(script.Parent.UIController)

local CarController = {}

local player = Players.LocalPlayer
local _controllers

-- Fahrgefühl (Studs, Sekunden). Spielfigur läuft 16, Auto fährt bis 55 (~ 70 km/h im Spielmaßstab)
local MAX_SPEED = 55
local REVERSE_SPEED = 18
local ACCEL = 24
local BRAKE = 70
local COAST = 16
local TURN_RATE = 1.6 -- rad/s bei voller Lenkung
local AUTO_SPEED = 45
local CURVE_SPEED = 20
local LANE = (WorldLayout.ASPHALT_W or 28) / 4 -- Mitte der rechten Fahrspur
local STEP = 4 -- Abstand der Routenpunkte

local drive -- aktuelles Auto { model, seat, base, linear, align, yaw, speed, route, ... }
local hud = {}

---------------------------------------------------------------------------
-- Straßennetz: Ring (geschlossen, im Uhrzeigersinn) und vier Zubringer/Ausfallstraßen
---------------------------------------------------------------------------
local ring = {} -- Mittellinie, Punkte im Uhrzeigersinn
local spurs = {} -- [k] = { a = Platz-Ende, b = Tunnel-Ende, j = Kreuzung, dir = Richtung nach außen }

local function rotCW(k, x, z)
	-- k Vierteldrehungen im Uhrzeigersinn (Nord -> Ost -> Süd -> West), x = Ost, z = Süd
	for _ = 1, k % 4 do
		x, z = -z, x
	end
	return x, z
end

local function buildNetwork()
	local R = WorldLayout.RING
	local rc = WorldLayout.RING_R
	local a = R - rc
	for k = 0, 3 do
		-- Nordseite von West nach Ost, dann Ecke Nordost (gedreht für die anderen Seiten)
		local n = math.floor(2 * a / STEP)
		for i = 0, n - 1 do
			local x, z = rotCW(k, -a + i * (2 * a / n), -R)
			table.insert(ring, Vector3.new(x, 0, z))
		end
		local arcSteps = math.max(4, math.floor(rc * math.pi / 2 / STEP))
		for i = 0, arcSteps - 1 do
			local ang = math.rad(-90 + 90 * i / arcSteps)
			local x, z = rotCW(k, a + rc * math.cos(ang), -a + rc * math.sin(ang))
			table.insert(ring, Vector3.new(x, 0, z))
		end
	end
	local limit = math.min(WorldLayout.WALL, WorldLayout.OUTER_END) - 10
	for k = 0, 3 do
		local ax, az = rotCW(k, 0, -WorldLayout.PLAZA)
		local bx, bz = rotCW(k, 0, -limit)
		local jx, jz = rotCW(k, 0, -R)
		local dx, dz = rotCW(k, 0, -1)
		spurs[k] = {
			a = Vector3.new(ax, 0, az),
			b = Vector3.new(bx, 0, bz),
			j = Vector3.new(jx, 0, jz),
			dir = Vector3.new(dx, 0, dz),
		}
	end
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function nearestRing(pos)
	local best, bestD = 1, math.huge
	for i, p in ipairs(ring) do
		local d = (p - pos).Magnitude
		if d < bestD then
			best, bestD = i, d
		end
	end
	return best, bestD
end

-- Abstand zur Zubringer-Mittellinie: Rückgabe Abstand, Position entlang (0 = Platz-Ende)
local function onSpur(spur, pos)
	local len = (spur.b - spur.a).Magnitude
	local t = math.clamp((pos - spur.a):Dot(spur.dir), 0, len)
	local p = spur.a + spur.dir * t
	return (pos - p).Magnitude, t
end

local function sampleLine(list, from, to)
	local len = (to - from).Magnitude
	local n = math.max(1, math.floor(len / STEP))
	for i = 1, n do
		table.insert(list, from:Lerp(to, i / n))
	end
end

-- Mittellinie -> rechte Fahrspur (rechts von der Fahrtrichtung)
local function toLane(points)
	local out = {}
	for i, p in ipairs(points) do
		local q = points[math.min(#points, i + 1)]
		local o = points[math.max(1, i - 1)]
		local dir = q - o
		if dir.Magnitude < 0.01 then
			table.insert(out, p)
		else
			dir = dir.Unit
			-- rechts von Blickrichtung (x = Ost, z = Süd): (-dz, dx)
			table.insert(out, p + Vector3.new(-dir.Z, 0, dir.X) * LANE)
		end
	end
	return out
end

local function lotAt(pos)
	for _, lot in ipairs(WorldLayout.Lots) do
		local r = lot.rect
		if pos.X >= r[1] - 2 and pos.X <= r[3] + 2 and pos.Z >= r[2] - 2 and pos.Z <= r[4] + 2 then
			return lot
		end
	end
	return nil
end

-- Route von pos zum Tour-Halt des Grundstücks. nil, Grund wenn nicht möglich.
local function planRoute(pos, plotIndex, forward)
	local stop
	for _, s in ipairs(WorldLayout.TourStops) do
		if s.plot == plotIndex then
			stop = WorldLayout.Tour[s.point]
		end
	end
	if not stop then
		return nil, "car_no_target"
	end
	local target = Vector3.new(stop[1], 0, stop[2])
	local iTarget = nearestRing(target)
	pos = flat(pos)
	local prefix = {} -- Punkte vor dem Straßennetz (Parkplatz -> Zufahrt)
	local lot = lotAt(pos)
	if lot and lot.drive then
		local e = Vector3.new(lot.drive[1], 0, lot.drive[2])
		local r = Vector3.new(lot.drive[3], 0, lot.drive[4])
		local d = (r - e).Unit
		-- Parkende Autos schauen zur Fahrgasse: erst in die Gasse, dann in ihr zum freien
		-- Streifen an der Zufahrt (16 breit), dort zur Ausfahrt und über die Rampe auf die Straße.
		local p1 = pos
		if forward and (pos - e):Dot(d) < -12 then
			p1 = pos + forward * 19.5
			sampleLine(prefix, pos, p1)
		end
		local p2 = p1 + d * ((e - p1):Dot(d) - 8)
		local p3 = e - d * 8
		sampleLine(prefix, p1, p2)
		sampleLine(prefix, p2, p3)
		sampleLine(prefix, p3, r + d * 4)
		pos = r + d * 4
	end
	-- Wo sind wir? Ring oder Zubringer
	local center = {}
	local iRing, dRing = nearestRing(pos)
	local bestSpur, dSpur, tSpur = nil, math.huge, 0
	for k = 0, 3 do
		local d, t = onSpur(spurs[k], pos)
		if d < dSpur then
			bestSpur, dSpur, tSpur = k, d, t
		end
	end
	local limit = WorldLayout.ROAD_W / 2 + 4
	if math.min(dRing, dSpur) > limit then
		return nil, "car_no_road"
	end
	local startIndex
	if dSpur < dRing then
		local spur = spurs[bestSpur]
		local here = spur.a + spur.dir * tSpur
		sampleLine(center, here, spur.j)
		startIndex = nearestRing(spur.j)
	else
		startIndex = iRing
	end
	-- Auf dem Ring den kürzeren Weg nehmen
	local n = #ring
	local cw = (iTarget - startIndex) % n
	local ccw = (startIndex - iTarget) % n
	local step = (cw <= ccw) and 1 or -1
	local count = math.min(cw, ccw)
	for i = 0, count do
		table.insert(center, ring[((startIndex - 1 + i * step) % n) + 1])
	end
	local route = toLane(center)
	-- Zielpunkt liegt auf der Tour-Spur (Innenseite); gegen den Uhrzeigersinn hält das Auto auf der Außenspur
	if step > 0 then
		table.insert(route, target)
	end
	local full = {}
	for _, p in ipairs(prefix) do
		table.insert(full, p)
	end
	for _, p in ipairs(route) do
		table.insert(full, p)
	end
	return full
end

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------
local function plotStatus(index)
	local folder = ReplicatedStorage:FindFirstChild("PlotStatus")
	local s = folder and folder:FindFirstChild("P" .. index)
	return {
		owner = s and s:GetAttribute("OwnerUserId") or 0,
		name = s and s:GetAttribute("OwnerName") or "",
		park = s and s:GetAttribute("ParkName") or "",
	}
end

local function closePicker()
	if hud.picker then
		hud.picker:Destroy()
		hud.picker = nil
	end
end

local function refreshHud()
	if not hud.gui then
		return
	end
	local auto = drive and drive.route ~= nil
	hud.stop.Visible = auto
	hud.target.Visible = not auto
	if auto then
		hud.status.Text = "🧭 " .. State.T("car_driving_to", drive.targetIndex)
	else
		hud.status.Text = State.T("car_hint")
	end
end

local function openPicker()
	closePicker()
	local picker = UI.Panel({ Name = "CarTargets", Size = UDim2.new(0, 560, 0, 420), Parent = hud.gui })
	hud.picker = picker
	UI.Label({ Text = "🧭 " .. State.T("car_choose_target"), Size = UDim2.new(1, -80, 0, 40), Position = UDim2.new(0, 16, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, Parent = picker, MaxTextSize = 26 })
	UI.Button({ Parent = picker, Text = "✖", Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(1, -10, 0, 8), AnchorPoint = Vector2.new(1, 0), Color = UI.Colors.red }, closePicker)
	local grid = UI.Create("ScrollingFrame", {
		Size = UDim2.new(1, -24, 1, -70),
		Position = UDim2.new(0, 12, 0, 60),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = picker,
	})
	UI.Create("UIGridLayout", { CellSize = UDim2.new(0, 170, 0, 72), CellPadding = UDim2.new(0, 8, 0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	local mine = State.data and State.data.plotIndex or 0
	for i, p in ipairs(WorldLayout.Plots) do
		local st = plotStatus(p.index)
		local tier = Config.PlotTiers[p.tier]
		local line2
		local color = UI.Colors.green
		if p.index == mine then
			line2 = "⭐ " .. State.T("land_yours")
			color = UI.Colors.blue
		elseif st.owner ~= 0 then
			line2 = "👤 " .. st.name
			color = UI.Colors.purple
		else
			line2 = "✅ " .. State.T("land_free")
		end
		local b = UI.Button({ Parent = grid, Text = ("%s %d\n%s"):format(tier and tier.icon or "", p.index, line2), Color = color, LayoutOrder = i, MaxTextSize = 18 }, function()
			closePicker()
			CarController.DriveTo(p.index)
		end)
		b.Size = UDim2.new(0, 170, 0, 72)
	end
end

local function buildHud()
	local gui = UI.Create("ScreenGui", { Name = "CarHud", ResetOnSpawn = false, IgnoreGuiInset = false, Parent = player:WaitForChild("PlayerGui") })
	hud.gui = gui
	local camera = workspace.CurrentCamera
	UI.Create("UIScale", { Scale = math.clamp(math.min(camera.ViewportSize.X / 1190, camera.ViewportSize.Y / 650), 0.6, 1.2), Parent = gui })
	local bar = UI.Create("Frame", {
		Size = UDim2.new(0, 640, 0, 120),
		Position = UDim2.new(0.5, 0, 1, -12),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = UI.Colors.panel,
		BackgroundTransparency = 0.1,
		Parent = gui,
	}, { UI.Corner(18), UI.Stroke(UI.Colors.purple, 3) })
	hud.speed = UI.Label({ Text = "0", Size = UDim2.new(0, 110, 0, 60), Position = UDim2.new(0, 12, 0, 8), TextColor3 = UI.Colors.purple, Parent = bar, MaxTextSize = 40 })
	UI.Label({ Text = "km/h", Size = UDim2.new(0, 110, 0, 24), Position = UDim2.new(0, 12, 0, 66), TextColor3 = UI.Colors.muted, Parent = bar, MaxTextSize = 18 })
	hud.status = UI.Label({ Text = "", Size = UDim2.new(1, -150, 0, 40), Position = UDim2.new(0, 135, 0, 6), TextXAlignment = Enum.TextXAlignment.Left, Parent = bar, MaxTextSize = 20 })
	hud.status.TextWrapped = true
	hud.target = UI.Button({ Parent = bar, Text = "🧭 " .. State.T("car_target"), Size = UDim2.new(0, 230, 0, 58), Position = UDim2.new(0, 135, 1, -10), AnchorPoint = Vector2.new(0, 1), Color = UI.Colors.blue }, openPicker)
	hud.stop = UI.Button({ Parent = bar, Text = "⏹ " .. State.T("car_auto_off"), Size = UDim2.new(0, 230, 0, 58), Position = UDim2.new(0, 135, 1, -10), AnchorPoint = Vector2.new(0, 1), Color = UI.Colors.orange }, function()
		CarController.StopAuto()
	end)
	UI.Button({ Parent = bar, Text = "🚪 " .. State.T("car_exit"), Size = UDim2.new(0, 230, 0, 58), Position = UDim2.new(1, -12, 1, -10), AnchorPoint = Vector2.new(1, 1), Color = UI.Colors.red }, function()
		CarController.Exit()
	end)
	refreshHud()
end

local function destroyHud()
	closePicker()
	if hud.gui then
		hud.gui:Destroy()
	end
	hud = {}
end

---------------------------------------------------------------------------
-- Fahren
---------------------------------------------------------------------------
local function yawOf(cf)
	local _, y = cf:ToEulerAnglesYXZ()
	return y
end

local function yawToward(dir)
	-- Blickrichtung von CFrame.Angles(0, yaw, 0) ist (-sin yaw, 0, -cos yaw)
	return math.atan2(-dir.X, -dir.Z)
end

local function angleDiff(a, b)
	return (a - b + math.pi) % (2 * math.pi) - math.pi
end

function CarController.IsDriving()
	return drive ~= nil
end

function CarController.StopAuto()
	if drive then
		drive.route = nil
		drive.targetIndex = nil
	end
	refreshHud()
end

function CarController.DriveTo(index)
	if not drive then
		return
	end
	local forward = flat(drive.base.CFrame.LookVector)
	local route, reason = planRoute(drive.base.Position, index, forward.Magnitude > 0.1 and forward.Unit or nil)
	if not route then
		UI.Toast(State.T(reason), UI.Colors.red)
		return
	end
	drive.route = route
	drive.routeIndex = 1
	drive.targetIndex = index
	drive.stuckTime = 0
	refreshHud()
end

function CarController.Exit()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false
		humanoid.Jump = true
	end
end

local function autopilot(dt, pos, forward)
	local route = drive.route
	-- Fortschritt: nächsten Punkt in den kommenden 30 suchen
	local best, bestD = drive.routeIndex, math.huge
	for i = drive.routeIndex, math.min(#route, drive.routeIndex + 30) do
		local d = (route[i] - pos).Magnitude
		if d < bestD then
			best, bestD = i, d
		end
	end
	drive.routeIndex = best
	local remaining = (route[#route] - pos).Magnitude
	if best >= #route - 1 and remaining < 8 then
		local index = drive.targetIndex
		CarController.StopAuto()
		UI.Toast("🏁 " .. State.T("car_arrived", index), UI.Colors.green)
		return 0, 0
	end
	-- Zielpunkt vorausschauend
	local look = 10 + math.abs(drive.speed) * 0.35
	local ti = best
	while ti < #route and (route[ti] - pos).Magnitude < look do
		ti = ti + 1
	end
	local toTarget = route[ti] - pos
	local wantYaw = toTarget.Magnitude > 0.5 and yawToward(toTarget) or drive.yaw
	-- Kurven erkennen: Richtungsänderung der nächsten ~30 Studs
	local a = route[math.min(#route, best + 1)] - route[best]
	local b = route[math.min(#route, best + 8)] - route[math.min(#route, best + 7)]
	local bend = 0
	if a.Magnitude > 0.1 and b.Magnitude > 0.1 then
		bend = math.abs(angleDiff(yawToward(a), yawToward(b)))
	end
	local wantSpeed = AUTO_SPEED
	if bend > 0.3 or math.abs(angleDiff(wantYaw, drive.yaw)) > 0.5 then
		wantSpeed = CURVE_SPEED
	end
	wantSpeed = math.min(wantSpeed, 6 + remaining * 0.8)
	-- Lenkung als -1..1 (rechts positiv wie beim VehicleSeat)
	local steer = math.clamp(-angleDiff(wantYaw, drive.yaw) * 2.5, -1, 1)
	local throttle = math.clamp((wantSpeed - drive.speed) / 10, -1, 1)
	-- Feststecken? Nach 3 s ohne Fortschritt ein Stück weiter auf die Route setzen
	local actual = drive.base.AssemblyLinearVelocity:Dot(forward)
	if wantSpeed > 8 and math.abs(actual) < 2 then
		drive.stuckTime = (drive.stuckTime or 0) + dt
		if drive.stuckTime > 3 then
			drive.stuckTime = 0
			local j = math.min(#route, best + 4)
			local dir = route[math.min(#route, j + 1)] - route[j]
			local yaw = dir.Magnitude > 0.1 and yawToward(dir) or drive.yaw
			drive.yaw = yaw
			drive.speed = 0
			drive.model:PivotTo(CFrame.new(route[j] + Vector3.new(0, drive.groundY + 0.4, 0)) * CFrame.Angles(0, yaw, 0))
		end
	else
		drive.stuckTime = 0
	end
	return throttle, steer
end

local function step(dt)
	if not drive then
		return
	end
	local base = drive.base
	if not base.Parent or base.Anchored then
		return
	end
	local seat = drive.seat
	local forward = flat(base.CFrame.LookVector)
	if forward.Magnitude < 0.1 then
		return
	end
	forward = forward.Unit
	local pos = flat(base.Position)
	local throttle, steer = seat.ThrottleFloat, seat.SteerFloat
	if drive.route then
		if math.abs(throttle) > 0.1 or math.abs(steer) > 0.1 then
			-- Spieler übernimmt selbst
			CarController.StopAuto()
		else
			throttle, steer = autopilot(dt, pos, forward)
		end
	end
	-- Geschwindigkeit
	local speed = drive.speed
	if throttle > 0.05 then
		if speed < 0 then
			speed = math.min(0, speed + BRAKE * dt)
		else
			speed = math.min(MAX_SPEED * throttle, speed + ACCEL * dt)
			if speed > MAX_SPEED * throttle then
				speed = math.max(MAX_SPEED * throttle, speed - COAST * dt)
			end
		end
	elseif throttle < -0.05 then
		if speed > 0 then
			speed = math.max(0, speed - BRAKE * dt * -throttle)
		else
			speed = math.max(-REVERSE_SPEED, speed - ACCEL * 0.6 * dt)
		end
	else
		if speed > 0 then
			speed = math.max(0, speed - COAST * dt)
		else
			speed = math.min(0, speed + COAST * dt)
		end
	end
	-- Gegen eine Wand? Dann nicht weiter "anschieben"
	local actual = base.AssemblyLinearVelocity:Dot(forward)
	if math.abs(speed) > math.abs(actual) + 12 then
		speed = actual + 12 * math.sign(speed)
	end
	drive.speed = speed
	-- Lenken (stärker bei mittlerer Geschwindigkeit, rückwärts umgekehrt)
	local grip = math.clamp(math.abs(speed) / 12, 0, 1)
	local dirSign = speed >= 0 and 1 or -1
	drive.yaw = drive.yaw - steer * TURN_RATE * grip * dirSign * dt
	drive.align.CFrame = CFrame.Angles(0, drive.yaw, 0)
	local heading = Vector3.new(-math.sin(drive.yaw), 0, -math.cos(drive.yaw))
	-- Plane-Modus: Geschwindigkeit in den Achsen X (PrimaryTangentAxis) und Z (SecondaryTangentAxis)
	drive.linear.PlaneVelocity = Vector2.new(heading.X * speed, heading.Z * speed)
	drive.steer = steer
	if hud.speed then
		hud.speed.Text = tostring(math.floor(math.abs(speed) * 1.3 + 0.5))
	end
end

---------------------------------------------------------------------------
-- Räder drehen + Motorgeräusch (für alle fahrenden Autos in der Nähe)
---------------------------------------------------------------------------
local carVisuals = {} -- [model] = { wheels = { { motor, radius, front, angle } }, engine }

local function visualsOf(model)
	local v = carVisuals[model]
	if v then
		return v
	end
	v = { wheels = {}, engine = nil }
	for _, wheel in ipairs(model:GetChildren()) do
		local hub = wheel:IsA("Model") and wheel.PrimaryPart
		local motor = hub and hub:FindFirstChild("WheelMotor")
		if motor then
			table.insert(v.wheels, {
				motor = motor,
				radius = hub:GetAttribute("Radius") or 1.1,
				front = wheel.Name:sub(6, 6) == "F",
				angle = 0,
			})
		end
	end
	local base = model.PrimaryPart
	v.engine = base and base:FindFirstChild("Engine")
	carVisuals[model] = v
	return v
end

local function animateCars(dt)
	local camera = workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position or Vector3.zero
	for _, model in ipairs(CollectionService:GetTagged("DrivableCar")) do
		local base = model.PrimaryPart
		if base and not base.Anchored and (base.Position - camPos).Magnitude < 300 then
			local v = visualsOf(model)
			local forward = base.CFrame.LookVector
			local speed = base.AssemblyLinearVelocity:Dot(forward)
			local steer = (drive and drive.model == model) and (drive.steer or 0) or 0
			for _, w in ipairs(v.wheels) do
				-- vorwärts (-Z) rollen = negative Drehung um X
				w.angle = (w.angle - speed / w.radius * dt) % (2 * math.pi)
				local turn = w.front and CFrame.Angles(0, -steer * 0.45, 0) or CFrame.new()
				w.motor.Transform = turn * CFrame.Angles(w.angle, 0, 0)
			end
			if v.engine then
				local t = math.clamp(math.abs(speed) / MAX_SPEED, 0, 1)
				v.engine.PlaybackSpeed = 0.8 + 0.8 * t
				local baseVolume = v.engine:GetAttribute("BaseVolume") or 0.3
				v.engine.Volume = baseVolume * (0.6 + 0.4 * t)
			end
		end
	end
end

local function startDriving(seat)
	local model = seat.Parent
	local base = model and model.PrimaryPart
	local linear = base and base:FindFirstChild("DriveVelocity")
	local align = base and base:FindFirstChild("DriveAlign")
	if not linear or not align then
		return
	end
	drive = {
		model = model,
		seat = seat,
		base = base,
		linear = linear,
		align = align,
		yaw = yawOf(base.CFrame),
		speed = 0,
		groundY = base.Position.Y - 0.1,
	}
	local prompt = model:FindFirstChild("CarPrompt", true)
	if prompt then
		prompt.Enabled = false
		drive.prompt = prompt
	end
	buildHud()
end

local function stopDriving()
	if drive and drive.prompt then
		drive.prompt.Enabled = true
	end
	drive = nil
	destroyHud()
end

local function onSeat(humanoid)
	humanoid.Seated:Connect(function(active, seatPart)
		if active and seatPart and seatPart:IsA("VehicleSeat") and seatPart.Name == "DriveSeat" and seatPart.Parent and seatPart.Parent:GetAttribute("Drivable") then
			startDriving(seatPart)
		elseif drive then
			stopDriving()
		end
	end)
	humanoid.Died:Connect(stopDriving)
end

function CarController.Init(controllers)
	_controllers = controllers
	buildNetwork()
	local function onCharacter(character)
		stopDriving()
		onSeat(character:WaitForChild("Humanoid"))
	end
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	RunService.Heartbeat:Connect(step)
	RunService.RenderStepped:Connect(animateCars)
	-- Prompt-Texte der Autos in der eigenen Sprache
	local function localize(model)
		local prompt = model:FindFirstChild("CarPrompt", true)
		if prompt then
			prompt.ActionText = State.T("car_enter")
		end
	end
	for _, model in ipairs(CollectionService:GetTagged("DrivableCar")) do
		task.spawn(localize, model)
	end
	CollectionService:GetInstanceAddedSignal("DrivableCar"):Connect(function(model)
		task.defer(localize, model)
	end)
end

-- Für Tests
CarController._planRoute = planRoute
CarController._buildNetwork = buildNetwork
CarController._ring = ring

return CarController
