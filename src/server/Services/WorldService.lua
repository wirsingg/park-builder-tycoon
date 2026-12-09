--[[
	Baut die Parkwelt außerhalb der Grundstücke: Boden, Ringstraße mit Kurven, Zubringer,
	Ausfallstraßen mit Tunneln, Parkplätze mit parkenden Autos, Seen, Wald, Berge, Laternen
	und den zentralen Platz (Spawn, Brunnen, Besucherzentrum, Bus-Haltestelle, Weltkarte).

	Alle Positionen kommen aus WorldLayout (erzeugt und auf Überschneidungen geprüft von
	tools/world/build_layout.py). Hier wird nur noch gebaut.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldLayout = require(Shared.WorldLayout)
local WorldModels = require(Shared.WorldModels)
local ModelFactory = require(Shared.ModelFactory)
local Audio = require(Shared.Audio)

local WorldService = {}

local Services
local rng = Random.new(20261209)

-- Höhen (Oberkante): Wiese -0.2, Fahrbahn 0.05, Gehweg 0.45, Platz 0.2, Grundstück 0
local ASPHALT = Color3.fromRGB(72, 74, 80)
local SIDEWALK = Color3.fromRGB(205, 200, 192)
local MARKING = Color3.fromRGB(245, 245, 240)
local GRASS = Color3.fromRGB(104, 184, 86)

local function part(parent, props)
	local p = Instance.new(props.Class or "Part")
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.CanTouch = false
	for k, v in pairs(props) do
		if k ~= "Class" and k ~= "Shape" then
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function folder(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

---------------------------------------------------------------------------
-- Licht
---------------------------------------------------------------------------
local function setupLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(120, 120, 140)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 165)
	Lighting.GlobalShadows = true
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.3
		atmosphere.Offset = 0.1
		atmosphere.Haze = 1.2
		atmosphere.Color = Color3.fromRGB(200, 225, 255)
		atmosphere.Decay = Color3.fromRGB(150, 190, 255)
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Saturation = 0.15
		cc.Contrast = 0.05
		cc.Parent = Lighting
	end
end

---------------------------------------------------------------------------
-- Straßen
---------------------------------------------------------------------------
-- Ein gerades Straßenstück: Mittellinie von a nach b (Vector3, y = 0), mit Gehwegen und Markierung
local function roadPiece(parent, a, b, opts)
	opts = opts or {}
	local length = (b - a).Magnitude
	if length < 0.01 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b) -- -Z entlang der Straße, X quer
	local extra = opts.overlap or 0
	local W = WorldLayout.ROAD_W
	local AW = WorldLayout.ASPHALT_W
	local SW = (W - AW) / 2
	part(parent, {
		Name = "Asphalt",
		Size = Vector3.new(AW + (opts.noSidewalk and SW * 2 or 0), 1, length + extra),
		CFrame = cf * CFrame.new(0, -0.45, 0),
		Color = ASPHALT,
		Material = Enum.Material.Asphalt,
	})
	if not opts.noSidewalk then
		for _, side in ipairs({ -1, 1 }) do
			local r = opts.radiusSide and opts.radiusSide[side]
			part(parent, {
				Name = "Sidewalk",
				Size = Vector3.new(SW, 1, (r or length) + extra),
				CFrame = cf * CFrame.new(side * (AW / 2 + SW / 2), -0.05, 0),
				Color = SIDEWALK,
				Material = Enum.Material.Pavement,
			})
		end
		for _, side in ipairs({ -1, 1 }) do
			part(parent, {
				Name = "EdgeLine",
				Size = Vector3.new(0.4, 0.05, length + extra),
				CFrame = cf * CFrame.new(side * (AW / 2 - 1), 0.07, 0),
				Color = MARKING,
				CanCollide = false,
				CanQuery = false,
			})
		end
	end
	if opts.dashes then
		local step = 14
		local count = math.floor(length / step)
		for i = 0, count - 1 do
			local t = -length / 2 + (i + 0.5) * (length / count)
			part(parent, {
				Name = "Dash",
				Size = Vector3.new(0.5, 0.05, 6),
				CFrame = cf * CFrame.new(0, 0.07, t),
				Color = MARKING,
				CanCollide = false,
				CanQuery = false,
			})
		end
	end
end

local function buildRoads(world)
	local roads = folder("Roads", world)
	for _, r in ipairs(WorldLayout.Roads) do
		local a = Vector3.new(r[1], 0, r[2])
		local b = Vector3.new(r[3], 0, r[4])
		roadPiece(roads, a, b, { dashes = true })
	end
	-- Kreuzungen: nur Fahrbahn (Gehwege enden an der Einmündung), mit Zebrastreifen zum Platz hin
	local W = WorldLayout.ROAD_W
	for _, j in ipairs(WorldLayout.Junctions) do
		part(roads, {
			Name = "Junction",
			Size = Vector3.new(W, 1, W),
			CFrame = CFrame.new(j[1], -0.45, j[2]),
			Color = ASPHALT,
			Material = Enum.Material.Asphalt,
		})
	end
	-- Kurven aus kurzen Stücken (Fahrbahn, Innen- und Außen-Gehweg)
	local AW = WorldLayout.ASPHALT_W
	local SW = (W - AW) / 2
	for _, c in ipairs(WorldLayout.Curves) do
		local cx, cz, radius, a0, a1 = c[1], c[2], c[3], math.rad(c[4]), math.rad(c[5])
		local steps = 12
		for i = 0, steps - 1 do
			local t0 = a0 + (a1 - a0) * i / steps
			local t1 = a0 + (a1 - a0) * (i + 1) / steps
			local tm = (t0 + t1) / 2
			local dir = Vector3.new(math.cos(tm), 0, math.sin(tm))
			local tangent = Vector3.new(-math.sin(tm), 0, math.cos(tm))
			local center = Vector3.new(cx, 0, cz)
			for _, band in ipairs({
				{ r = radius, w = AW, y = -0.45, color = ASPHALT, mat = Enum.Material.Asphalt, name = "Asphalt" },
				{ r = radius - AW / 2 - SW / 2, w = SW, y = -0.05, color = SIDEWALK, mat = Enum.Material.Pavement, name = "Sidewalk" },
				{ r = radius + AW / 2 + SW / 2, w = SW, y = -0.05, color = SIDEWALK, mat = Enum.Material.Pavement, name = "Sidewalk" },
			}) do
				local outerR = band.r + band.w / 2
				local chord = 2 * outerR * math.sin(math.abs(t1 - t0) / 2) + 0.3
				local pos = center + dir * band.r
				part(roads, {
					Name = band.name,
					Size = Vector3.new(band.w, 1, chord),
					CFrame = CFrame.lookAt(pos, pos + tangent) * CFrame.new(0, band.y, 0),
					Color = band.color,
					Material = band.mat,
				})
			end
			if i % 2 == 0 then
				local pos = center + dir * radius
				part(roads, {
					Name = "Dash",
					Size = Vector3.new(0.5, 0.05, 5),
					CFrame = CFrame.lookAt(pos, pos + tangent) * CFrame.new(0, 0.07, 0),
					Color = MARKING,
					CanCollide = false,
					CanQuery = false,
				})
			end
		end
	end
	-- Laternen
	local lamps = folder("StreetLamps", world)
	for _, l in ipairs(WorldLayout.Lamps) do
		local lamp = WorldModels.Build("StreetLamp")
		lamp:PivotTo(CFrame.new(l[1], 0.45, l[2]) * WorldModels.Facing(l[3]))
		lamp.Parent = lamps
	end
	-- Tunnel am Ende der Ausfallstraßen
	for _, t in ipairs(WorldLayout.Tunnels) do
		local facing = WorldModels.Facing(t[3])
		local look = facing * Vector3.new(0, 0, -1) -- Vorderseite zeigt zur Weltmitte
		local portal = WorldModels.Build("TunnelPortal")
		portal:PivotTo(CFrame.new(Vector3.new(t[1], 0, t[2]) - look * 15) * facing)
		portal.Parent = roads
	end
end

---------------------------------------------------------------------------
-- Parkplätze mit Autos
---------------------------------------------------------------------------
local CAR_BY_COLOR = { "CarHatch", "CarSedan", "CarVan", "CarSUV", "CarSedan", "CarHatch" }

local function buildLots(world)
	local lots = folder("ParkingLots", world)
	for _, lot in ipairs(WorldLayout.Lots) do
		local x1, z1, x2, z2 = lot.rect[1], lot.rect[2], lot.rect[3], lot.rect[4]
		local model = Instance.new("Model")
		model.Name = "ParkingLot"
		part(model, {
			Name = "Asphalt",
			Size = Vector3.new(x2 - x1, 1, z2 - z1),
			CFrame = CFrame.new((x1 + x2) / 2, -0.45, (z1 + z2) / 2),
			Color = Color3.fromRGB(84, 86, 92),
			Material = Enum.Material.Asphalt,
		})
		for _, ln in ipairs(lot.lines) do
			local a = Vector3.new(ln[1], 0, ln[2])
			local b = Vector3.new(ln[3], 0, ln[4])
			local len = (b - a).Magnitude
			part(model, {
				Name = "Line",
				Size = Vector3.new(0.35, 0.05, len),
				CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, 0.07, 0),
				Color = MARKING,
				CanCollide = false,
				CanQuery = false,
			})
		end
		-- "P"-Schild an der Zufahrt
		local signPos
		if lot.access == "N" then
			signPos = Vector3.new(x1 + 3, 0, z1 + 3)
		elseif lot.access == "S" then
			signPos = Vector3.new(x2 - 3, 0, z2 - 3)
		elseif lot.access == "E" then
			signPos = Vector3.new(x2 - 3, 0, z1 + 3)
		else
			signPos = Vector3.new(x1 + 3, 0, z2 - 3)
		end
		part(model, { Name = "SignPole", Size = Vector3.new(0.4, 9, 0.4), CFrame = CFrame.new(signPos + Vector3.new(0, 4.5, 0)), Color = Color3.fromRGB(90, 95, 105), Material = Enum.Material.Metal })
		local sign = part(model, { Name = "Sign", Size = Vector3.new(3.4, 3.4, 0.3), CFrame = CFrame.new(signPos + Vector3.new(0, 9.5, 0)), Color = Color3.fromRGB(40, 100, 220) })
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.CanvasSize = Vector2.new(100, 100)
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Text = "P"
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextColor3 = Color3.new(1, 1, 1)
			label.Parent = gui
			gui.Parent = sign
		end
		-- Zufahrt: abgesenkter Bordstein über den Gehweg (Rampe hoch, Platte, Rampe runter)
		if lot.drive then
			local e = Vector3.new(lot.drive[1], 0, lot.drive[2])
			local r = Vector3.new(lot.drive[3], 0, lot.drive[4])
			local d = (r - e).Unit
			local len = (r - e).Magnitude
			local mid = (e + r) / 2
			part(model, {
				Name = "Driveway",
				Size = Vector3.new(14, 1, len),
				CFrame = CFrame.lookAt(mid, mid + d) * CFrame.new(0, -0.05, 0),
				Color = Color3.fromRGB(176, 172, 166),
				Material = Enum.Material.Pavement,
			})
			-- WedgePart: hohe Seite bei +Z. Straßenseite steigt zur Platte hin an, Parkplatzseite auch.
			local roadPos = r + d * 1.5 + Vector3.new(0, 0.25, 0)
			part(model, {
				Class = "WedgePart",
				Name = "DrivewayRamp",
				Size = Vector3.new(14, 0.4, 3),
				CFrame = CFrame.lookAt(roadPos, roadPos + d),
				Color = Color3.fromRGB(176, 172, 166),
				Material = Enum.Material.Pavement,
			})
			local lotPos = e - d * 1.5 + Vector3.new(0, 0.25, 0)
			part(model, {
				Class = "WedgePart",
				Name = "DrivewayRamp",
				Size = Vector3.new(14, 0.4, 3),
				CFrame = CFrame.lookAt(lotPos, lotPos - d),
				Color = Color3.fromRGB(176, 172, 166),
				Material = Enum.Material.Pavement,
			})
		end
		for _, c in ipairs(lot.cars) do
			local id = CAR_BY_COLOR[(c[4] % #CAR_BY_COLOR) + 1]
			local car = WorldModels.Build(id)
			car:PivotTo(CFrame.new(c[1] + rng:NextNumber(-0.3, 0.3), 0.05, c[2] + rng:NextNumber(-0.3, 0.3)) * WorldModels.Facing(c[3]) * CFrame.Angles(0, rng:NextNumber(-0.04, 0.04), 0))
			car.Parent = model
			-- Einsteigen und Fahren: CarService
			CollectionService:AddTag(car, "DrivableCar")
		end
		model.Parent = lots
	end
end

---------------------------------------------------------------------------
-- Natur
---------------------------------------------------------------------------
local function rock(parent, x, z, size)
	part(parent, {
		Name = "Rock",
		Size = Vector3.new(size * 1.4, size, size * 1.1),
		CFrame = CFrame.new(x, size * 0.25, z) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)),
		Color = Color3.fromRGB(150, 150, 160),
		Material = Enum.Material.Slate,
	})
end

local function placeDeco(parent, itemId, cf, scale)
	local model = ModelFactory.Build(itemId)
	if model.PrimaryPart then
		model.PrimaryPart.CanQuery = false
	end
	if scale and scale ~= 1 then
		model:ScaleTo(scale)
	end
	model:PivotTo(cf)
	model.Parent = parent
	return model
end

local function buildNature(world)
	local nature = folder("Nature", world)
	for i, t in ipairs(WorldLayout.Trees) do
		local tree = placeDeco(nature, t[3], CFrame.new(t[1], -0.2, t[2]) * CFrame.Angles(0, t[5], 0), t[4])
		if i % 16 == 0 and tree.PrimaryPart then
			Audio.SetPlaying(Audio.Loop("loop_birds", tree.PrimaryPart), true)
		end
	end
	for _, r in ipairs(WorldLayout.Rocks) do
		rock(nature, r[1], r[2], r[3])
	end
	for _, lake in ipairs(WorldLayout.Lakes) do
		local x, z, r = lake[1], lake[2], lake[3]
		part(nature, {
			Name = "LakeShore",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1, r * 2 + 7, r * 2 + 7),
			CFrame = CFrame.new(x, -0.62, z) * CFrame.Angles(0, 0, math.pi / 2),
			Color = Color3.fromRGB(230, 210, 160),
			Material = Enum.Material.Sand,
		})
		local water = part(nature, {
			Name = "Lake",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1, r * 2, r * 2),
			CFrame = CFrame.new(x, -0.55, z) * CFrame.Angles(0, 0, math.pi / 2),
			Color = Color3.fromRGB(63, 160, 220),
			Material = Enum.Material.Glass,
			Transparency = 0.15,
			CanCollide = false,
		})
		Audio.SetPlaying(Audio.Loop("loop_water", water), true)
		-- Seerosen
		for i = 1, 6 do
			local a = rng:NextNumber(0, math.pi * 2)
			local d = rng:NextNumber(r * 0.3, r * 0.85)
			part(nature, {
				Name = "LilyPad",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.1, 3, 3),
				CFrame = CFrame.new(x + math.cos(a) * d, 0.0, z + math.sin(a) * d) * CFrame.Angles(0, 0, math.pi / 2),
				Color = Color3.fromRGB(80, 170, 80),
				CanCollide = false,
			})
		end
	end
	-- Berge
	local mountains = folder("Mountains", world)
	local variants = { "MountainA", "MountainB", "MountainC" }
	for _, m in ipairs(WorldLayout.Mountains) do
		local model = WorldModels.Build(variants[(m[5] % 3) + 1])
		if m[3] ~= 1 then
			model:ScaleTo(m[3])
		end
		model:PivotTo(CFrame.new(m[1], -2, m[2]) * CFrame.Angles(0, m[4], 0))
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
				d.CastShadow = false
			end
		end
		model.Parent = mountains
	end
end

---------------------------------------------------------------------------
-- Boden und Weltgrenze
---------------------------------------------------------------------------
local function buildGround(world)
	local size = 1400
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part(world, {
				Name = "Ground",
				Size = Vector3.new(size, 1, size),
				CFrame = CFrame.new(sx * size / 2, -0.7, sz * size / 2),
				Color = GRASS,
				Material = Enum.Material.Grass,
			})
		end
	end
	local wall = WorldLayout.WALL
	for i = 0, 3 do
		local cf = CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 100, -wall - 1)
		part(world, {
			Name = "WorldBorder",
			Size = Vector3.new(wall * 2 + 4, 200, 2),
			CFrame = cf,
			Transparency = 1,
			CanQuery = false,
		})
	end
end

---------------------------------------------------------------------------
-- Zentraler Platz
---------------------------------------------------------------------------
local function buildPlaza(world)
	local P = WorldLayout.PLAZA
	local plaza = folder("Plaza", world)
	part(plaza, {
		Name = "Plaza",
		Size = Vector3.new(P * 2, 1, P * 2),
		CFrame = CFrame.new(0, -0.3, 0),
		Color = Color3.fromRGB(235, 220, 200),
		Material = Enum.Material.Pavement,
	})
	-- bunte Ringe ums Zentrum
	local colors = { ModelFactory.Colors.pink, ModelFactory.Colors.yellow, ModelFactory.Colors.teal }
	for i, r in ipairs({ 44, 64, 84 }) do
		part(plaza, {
			Name = "PlazaRing",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.1, r * 2, r * 2),
			CFrame = CFrame.new(0, 0.2 + i * 0.002, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = colors[i],
			CanCollide = false,
			CanQuery = false,
		})
		part(plaza, {
			Name = "PlazaRingInner",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.1, r * 2 - 8, r * 2 - 8),
			CFrame = CFrame.new(0, 0.21 + i * 0.002, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = Color3.fromRGB(235, 220, 200),
			Material = Enum.Material.Pavement,
			CanCollide = false,
			CanQuery = false,
		})
	end
	local L = WorldLayout.Plaza
	local fountain = ModelFactory.Build("Fountain")
	fountain:ScaleTo(2.5)
	fountain:PivotTo(CFrame.new(L.fountain[1], 0.2, L.fountain[2]))
	fountain.Parent = plaza
	Audio.SetPlaying(Audio.Loop("loop_fountain", fountain.PrimaryPart), true)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		placeDeco(plaza, "FlowerBed", CFrame.new(math.cos(a) * 17, 0.2, math.sin(a) * 17), 1.3)
	end
	-- Kirschbäume, Bänke und Laternen an den Ecken
	for _, x in ipairs({ -100, 100 }) do
		for _, z in ipairs({ -100, 100 }) do
			placeDeco(plaza, "TreeCherry", CFrame.new(x, 0.2, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), 2.6)
			for _, off in ipairs({ -1, 1 }) do
				placeDeco(plaza, "FlowerBed", CFrame.new(x + off * 9, 0.2, z), 1.2)
			end
			placeDeco(plaza, "Bench", CFrame.new(x - math.sign(x) * 14, 0.2, z) * CFrame.Angles(0, math.sign(x) * math.pi / 2, 0), 1.2)
		end
	end
	for _, pos in ipairs({ { -40, -40 }, { 40, -40 }, { -40, 40 }, { 40, 40 }, { -120, 0 }, { 120, 0 }, { 0, -120 } }) do
		placeDeco(plaza, "Lamp", CFrame.new(pos[1] + 26, 0.2, pos[2] + 26), 1.6)
	end

	local vc = WorldModels.Build("VisitorCenter")
	vc:PivotTo(CFrame.new(L.visitorCenter[1], 0.2, L.visitorCenter[2]) * WorldModels.Facing(L.visitorCenter[3]))
	vc.Parent = plaza
	WorldService.SignText(vc, "Board", "🎡 Besucherzentrum · Visitor Center")

	local stop = WorldModels.Build("BusStop")
	stop:PivotTo(CFrame.new(L.tourStop[1], 0.05, L.tourStop[2]) * WorldModels.Facing(L.tourStop[3]))
	part(plaza, {
		Name = "BusStopPad",
		Size = Vector3.new(10, 1, 20),
		CFrame = CFrame.new(L.tourStop[1], -0.45, L.tourStop[2]),
		Color = SIDEWALK,
		Material = Enum.Material.Pavement,
	})
	stop.Parent = plaza
	WorldService.SignText(stop, "Board", "🚌 Tour")
	WorldService.TourStop = stop
	local tourPrompt = Instance.new("ProximityPrompt")
	tourPrompt.Name = "TourPrompt"
	tourPrompt.ActionText = "Tour starten"
	tourPrompt.ObjectText = "🚌 Erkundungstour"
	tourPrompt.HoldDuration = 0
	tourPrompt.MaxActivationDistance = 14
	tourPrompt.RequiresLineOfSight = false
	tourPrompt.Parent = stop.PrimaryPart

	local board = WorldModels.Build("MapBoard")
	board:PivotTo(CFrame.new(L.mapBoard[1], 0.2, L.mapBoard[2]) * WorldModels.Facing(L.mapBoard[3]))
	board.Parent = plaza
	WorldService.MapBoard = board
	local mapPrompt = Instance.new("ProximityPrompt")
	mapPrompt.Name = "MapPrompt"
	mapPrompt.ActionText = "Karte öffnen"
	mapPrompt.ObjectText = "🗺️ Parkwelt"
	mapPrompt.HoldDuration = 0
	mapPrompt.MaxActivationDistance = 16
	mapPrompt.RequiresLineOfSight = false
	mapPrompt.Parent = board.PrimaryPart

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 0.4, 12)
	spawn.CFrame = CFrame.new(L.spawn[1], 0.25, L.spawn[2]) * CFrame.Angles(0, 0, 0)
	spawn.Color = ModelFactory.Colors.purple
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = plaza
	WorldService.SpawnCFrame = CFrame.new(L.spawn[1], 4, L.spawn[2]) * CFrame.Angles(0, math.pi, 0)
end

-- Text auf ein Schild-Teil schreiben (beide Seiten)
function WorldService.SignText(model, partName, text, color)
	local target = model:FindFirstChild(partName, true)
	if not target then
		return
	end
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = target:FindFirstChild("Sign_" .. face.Name)
		if not gui then
			gui = Instance.new("SurfaceGui")
			gui.Name = "Sign_" .. face.Name
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 30
			gui.LightInfluence = 0.3
			local label = Instance.new("TextLabel")
			label.Name = "Label"
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextWrapped = true
			label.Parent = gui
			gui.Parent = target
		end
		gui.Label.Text = text
		gui.Label.TextColor3 = color or Color3.fromRGB(255, 255, 255)
	end
end

---------------------------------------------------------------------------
function WorldService.Init(services)
	Services = services
	for _, name in ipairs({ "Baseplate", "SpawnLocation" }) do
		local existing = workspace:FindFirstChild(name)
		if existing and existing:IsA("BasePart") then
			existing:Destroy()
		end
	end
	setupLighting()
	local world = Instance.new("Folder")
	world.Name = "World"
	world.Parent = workspace
	WorldService.Folder = world
	buildGround(world)
	buildPlaza(world)
	buildRoads(world)
	buildLots(world)
	buildNature(world)
end

function WorldService.Start() end

return WorldService
