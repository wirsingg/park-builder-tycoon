--[[
	Autos auf den Parkplätzen: einsteigen, selbst fahren oder per Autopilot zu einem Grundstück fahren.

	- Jedes parkende Auto (Tag "DrivableCar", gebaut von WorldService) bekommt einen
	  ProximityPrompt "Einsteigen". Ist der Fahrersitz frei, wird man Fahrer, sonst Beifahrer.
	- Alle Teile sind an die unsichtbare "Base" geschweißt. Parkt das Auto, ist die Base verankert.
	  Beim Fahren wird sie gelöst und der Fahrer bekommt die Physik (Network Owner).
	- Gefahren wird ohne Radphysik: Vier unsichtbare, reibungsfreie Gleitkugeln (Radius 0,6) tragen
	  das Auto. Sie rollen über Bordsteine (0,4) und Wiese – man kann durch die ganze Welt fahren.
	  In die Parks kommt man nicht: Zaun, und im Tor eine Sperre, die nur Autos aufhält ("CarBlocker").
	- Räder (WheelFL/FR/RL/RR) hängen per Motor6D an der Base; drehen tun sie auf jedem Client (CarController).
	- Motorsound (engine_hatch/sedan/van/suv) läuft, solange jemand am Steuer sitzt.
	  LinearVelocity (waagerecht) und AlignOrientation (aufrecht + Richtung) steuert der Fahrer-Client
	  (CarController), die Werte setzt nur der Client, der die Physik besitzt.
	- Steigt niemand mehr ein, fährt das Auto nach CAR_RETURN_TIME Sekunden zurück auf seinen Platz.
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared.Localization)
local Audio = require(Shared.Audio)

local ENGINE_SOUND = { CarHatch = "engine_hatch", CarSedan = "engine_sedan", CarVan = "engine_van", CarSUV = "engine_suv" }

local CarService = {}

local CAR_RETURN_TIME = 45 -- Sekunden ohne Insassen, bis das Auto zurück auf den Parkplatz fährt
local FALL_LIMIT = -30

local cars = {} -- [model] = { home, base, drive, passengers, lastUsed, driver }

local function occupied(car)
	if car.drive.Occupant then
		return true
	end
	for _, seat in ipairs(car.passengers) do
		if seat.Occupant then
			return true
		end
	end
	return false
end

local function setParked(car, parked)
	if parked then
		car.linear.Enabled = false
		car.align.Enabled = false
		car.base.AssemblyLinearVelocity = Vector3.zero
		car.base.AssemblyAngularVelocity = Vector3.zero
		car.base.Anchored = true
	else
		car.align.CFrame = CFrame.Angles(0, select(2, car.base.CFrame:ToEulerAnglesYXZ()), 0)
		car.linear.PlaneVelocity = Vector2.zero
		car.base.Anchored = false
		car.linear.Enabled = true
		car.align.Enabled = true
	end
end

local function returnHome(car)
	if occupied(car) then
		return
	end
	setParked(car, true)
	car.model:PivotTo(car.home)
	car.model:SetAttribute("Driving", false)
	car.driver = nil
end

-- Spieler neben dem Auto absetzen (sonst steht er nach dem Aussteigen im Dach)
local function placeBeside(car, humanoid, side)
	local character = humanoid and humanoid.Parent
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local width = car.model:GetAttribute("CarWidth") or 6
	local pos = car.base.CFrame * CFrame.new(side * (width / 2 + 2.5), 3.2, 0)
	task.defer(function()
		if character.Parent then
			character:PivotTo(CFrame.new(pos.Position) * CFrame.Angles(0, select(2, car.base.CFrame:ToEulerAnglesYXZ()), 0))
		end
	end)
end

local function prepare(model)
	local base = model.PrimaryPart
	local drive = model:FindFirstChild("DriveSeat")
	if not base or not drive then
		return
	end
	local width = model:GetAttribute("CarWidth") or 6
	local length = model:GetAttribute("CarLength") or 13
	local baseCF = base.CFrame

	-- Gleitkugeln (tragen das Auto, reibungsfrei)
	local slick = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local skid = Instance.new("Part")
			skid.Name = "Skid"
			skid.Shape = Enum.PartType.Ball
			skid.Size = Vector3.new(1.2, 1.2, 1.2)
			-- Base liegt mit der Mitte 0.1 über dem Modell-Ursprung (Unterseite des Autos)
			skid.CFrame = baseCF * CFrame.new(sx * (width / 2 - 1), 0.5, sz * (length / 2 - 2))
			skid.Transparency = 1
			skid.CanCollide = true
			skid.CanQuery = false
			skid.CanTouch = false
			skid.CustomPhysicalProperties = slick
			skid.Anchored = true
			skid.Parent = model
		end
	end

	-- Räder: Nabe ("Chassis") auf die Mitte des Rad-Meshes setzen, Teile an die Nabe schweißen,
	-- Nabe per Motor6D an die Base (dreht sich auf den Clients)
	local wheelOf = {}
	for _, wheel in ipairs(model:GetChildren()) do
		local hub = wheel:IsA("Model") and wheel.PrimaryPart
		if hub and wheel.Name:match("^Wheel") then
			local mesh
			for _, d in ipairs(wheel:GetDescendants()) do
				if d:IsA("BasePart") and d ~= hub then
					wheelOf[d] = hub
					if not mesh or d.Size.Magnitude > mesh.Size.Magnitude then
						mesh = d
					end
				end
			end
			if mesh then
				hub.CFrame = CFrame.new(mesh.Position) * baseCF.Rotation
				hub:SetAttribute("Radius", math.max(mesh.Size.Y, mesh.Size.Z) / 2)
			else
				hub:SetAttribute("Radius", 1.1)
			end
			wheelOf[hub] = false
		end
	end

	-- Alles an die Base (bzw. Radteile an ihre Nabe) schweißen
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= base then
			d.Anchored = false
			if d.Name ~= "Skid" and d.Name ~= "Collider" then
				d.Massless = true
			end
			if d.CanCollide then
				d.CollisionGroup = "Cars"
			end
			local hub = wheelOf[d]
			if hub == false then
				local motor = Instance.new("Motor6D")
				motor.Name = "WheelMotor"
				motor.Part0 = base
				motor.Part1 = d
				motor.C0 = base.CFrame:ToObjectSpace(d.CFrame)
				motor.C1 = CFrame.new()
				motor.Parent = d
			else
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = hub or base
				weld.Part1 = d
				weld.Parent = d
			end
		end
	end
	base.CanCollide = false
	base.Anchored = true

	local engineKey = ENGINE_SOUND[model.Name]
	local engine = engineKey and Audio.Available(engineKey) and Audio.Loop(engineKey, base) or nil
	if engine then
		engine.Name = "Engine"
		engine:SetAttribute("BaseVolume", engine.Volume)
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "DriveAttachment"
	attachment.Parent = base
	local linear = Instance.new("LinearVelocity")
	linear.Name = "DriveVelocity"
	linear.Attachment0 = attachment
	linear.RelativeTo = Enum.ActuatorRelativeTo.World
	linear.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	linear.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	linear.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	linear.MaxForce = 400000
	linear.Enabled = false
	linear.Parent = base
	local align = Instance.new("AlignOrientation")
	align.Name = "DriveAlign"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = 10000000
	align.MaxAngularVelocity = 6
	align.Responsiveness = 40
	align.Enabled = false
	align.Parent = base

	local passengers = {}
	for _, seat in ipairs(model:GetChildren()) do
		if seat:IsA("Seat") and seat.Name == "PassengerSeat" then
			table.insert(passengers, seat)
		end
	end

	local car = {
		model = model,
		home = model:GetPivot(),
		base = base,
		drive = drive,
		passengers = passengers,
		linear = linear,
		align = align,
		engine = engine,
		lastUsed = 0,
	}
	cars[model] = car
	model:SetAttribute("Drivable", true)
	model:SetAttribute("Driving", false)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CarPrompt"
	prompt.ActionText = Localization.Get("car_enter", "de")
	prompt.ObjectText = "🚗"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.Parent = model:FindFirstChild("Collider") or base

	prompt.Triggered:Connect(function(player)
		CarService.Enter(player, model)
	end)

	-- Insassen verfolgen (zum Absetzen neben dem Auto)
	local function watch(seat, side)
		local last
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			if seat.Occupant then
				last = seat.Occupant
				car.lastUsed = os.clock()
			else
				if last then
					placeBeside(car, last, side)
				end
				last = nil
				car.lastUsed = os.clock()
				if seat == drive then
					-- Fahrer weg: anhalten, Physik zurück an den Server
					car.driver = nil
					car.linear.PlaneVelocity = Vector2.zero
					if not car.base.Anchored then
						pcall(function()
							car.base:SetNetworkOwner(nil)
						end)
					end
				end
			end
			model:SetAttribute("Driving", drive.Occupant ~= nil)
			Audio.SetPlaying(car.engine, drive.Occupant ~= nil)
		end)
	end
	watch(drive, -1)
	for _, seat in ipairs(passengers) do
		watch(seat, base.CFrame:ToObjectSpace(seat.CFrame).Position.X < 0 and -1 or 1)
	end
end

local function humanoidOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return nil
	end
	return humanoid
end

function CarService.Enter(player, model)
	local car = cars[model]
	local humanoid = humanoidOf(player)
	if not car or not humanoid then
		return
	end
	if not car.drive.Occupant then
		if car.base.Anchored then
			setParked(car, false)
		end
		car.driver = player
		car.lastUsed = os.clock()
		pcall(function()
			car.base:SetNetworkOwner(player)
		end)
		car.drive:Sit(humanoid)
		return
	end
	for _, seat in ipairs(car.passengers) do
		if not seat.Occupant then
			seat:Sit(humanoid)
			return
		end
	end
end

function CarService.Init()
	-- Autos fahren nicht durch Parktore: Die Sperre dort kollidiert nur mit Autos
	for _, name in ipairs({ "Cars", "CarBlocker" }) do
		pcall(function()
			PhysicsService:RegisterCollisionGroup(name)
		end)
	end
	for _, group in ipairs(PhysicsService:GetRegisteredCollisionGroups()) do
		if group.name ~= "Cars" then
			PhysicsService:CollisionGroupSetCollidable("CarBlocker", group.name, false)
		end
	end
	PhysicsService:CollisionGroupSetCollidable("CarBlocker", "Cars", true)
end

function CarService.Start()
	for _, model in ipairs(CollectionService:GetTagged("DrivableCar")) do
		prepare(model)
	end
	CollectionService:GetInstanceAddedSignal("DrivableCar"):Connect(prepare)

	Players.PlayerRemoving:Connect(function(player)
		for _, car in pairs(cars) do
			if car.driver == player then
				car.driver = nil
			end
		end
	end)

	-- Verlassene oder abgestürzte Autos zurück auf den Parkplatz
	task.spawn(function()
		while true do
			task.wait(5)
			local now = os.clock()
			for _, car in pairs(cars) do
				if not car.base.Anchored then
					local fell = car.base.Position.Y < FALL_LIMIT
					if fell or (not occupied(car) and now - car.lastUsed > CAR_RETURN_TIME) then
						if fell then
							-- Insassen retten
							for _, seat in ipairs({ car.drive, table.unpack(car.passengers) }) do
								local weld = seat:FindFirstChild("SeatWeld")
								if weld then
									weld:Destroy()
								end
							end
							car.lastUsed = 0
							task.wait()
						end
						returnHome(car)
					end
				end
			end
		end
	end)
end

return CarService
