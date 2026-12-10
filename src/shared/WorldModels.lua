--[[
	Modelle der Parkwelt (außerhalb der Parks): Metallzaun, Autos, Straßenlaternen, Berge, Tunnel,
	Tour-Bus, Haltestelle, Besucherzentrum, "Zu verkaufen"-Schild, Weltkarten-Tafel.

	Jedes Modell wird um den Ursprung gebaut: Mitte der Unterseite auf Bodenhöhe, Vorderseite = -Z
	(wie die Blender-Modelle in tools/blender/world.py). PrimaryPart "Base" ist unsichtbar.
	Teile mit Namen "PH_..." sind nur Platzhalter-Optik: Sind die Blender-Meshes geladen, werden sie entfernt.
	"Collider"-Teile sind unsichtbar und sorgen für die Kollision. Teile "Screen"/"Board" tragen Texte.

	WorldModels.Facing(q): Drehung, damit die Vorderseite in Richtung q zeigt
	(q = 0 +Z/Süden, 1 +X/Osten, 2 -Z/Norden, 3 -X/Westen).
]]

local MeshLibrary = require(script.Parent.MeshLibrary)

local WorldModels = {}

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

local function ph(parent, props)
	props.Name = "PH_" .. (props.Name or "Part")
	if props.CanCollide == nil then
		props.CanCollide = false
	end
	return part(parent, props)
end

local function collider(parent, size, cf)
	return part(parent, {
		Name = "Collider",
		Size = size,
		CFrame = cf,
		Transparency = 1,
		CanCollide = true,
		CanQuery = false,
	})
end

local function newModel(name, w, d)
	local model = Instance.new("Model")
	model.Name = name
	local base = part(model, {
		Name = "Base",
		Size = Vector3.new(w, 0.2, d),
		CFrame = CFrame.new(0, 0.1, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	model.PrimaryPart = base
	return model
end

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function cyl(parent, name, cf, diameter, height, color, material)
	-- stehender Zylinder (Achse = Y)
	return ph(parent, {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = cf * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	})
end

WorldModels.Facing = function(q)
	return CFrame.Angles(0, (q + 2) * math.pi / 2, 0)
end

local builders = {}

-- Zaunfeld: 16 Studs lang (X), 5.5 hoch, Pfosten am -X-Ende
WorldModels.FENCE_LEN = 16
WorldModels.FENCE_H = 5.5
builders.MetalFence = function()
	local m = newModel("MetalFence", 16, 0.6)
	local metal = rgb(52, 78, 66)
	collider(m, Vector3.new(16, 5.5, 0.4), CFrame.new(0, 2.75, 0))
	ph(m, { Name = "Post", Size = Vector3.new(0.5, 5.8, 0.5), CFrame = CFrame.new(-7.75, 2.9, 0), Color = metal, Material = Enum.Material.Metal })
	ph(m, { Name = "RailTop", Size = Vector3.new(16, 0.25, 0.25), CFrame = CFrame.new(0, 4.9, 0), Color = metal, Material = Enum.Material.Metal })
	ph(m, { Name = "RailBottom", Size = Vector3.new(16, 0.25, 0.25), CFrame = CFrame.new(0, 0.8, 0), Color = metal, Material = Enum.Material.Metal })
	ph(m, { Name = "Bars", Size = Vector3.new(15.4, 4.4, 0.08), CFrame = CFrame.new(0, 2.85, 0), Color = metal, Material = Enum.Material.DiamondPlate, Transparency = 0.55 })
	return m
end

builders.MetalFencePost = function()
	local m = newModel("MetalFencePost", 0.8, 0.8)
	local metal = rgb(52, 78, 66)
	collider(m, Vector3.new(0.6, 5.8, 0.6), CFrame.new(0, 2.9, 0))
	ph(m, { Name = "Post", Size = Vector3.new(0.6, 5.8, 0.6), CFrame = CFrame.new(0, 2.9, 0), Color = metal, Material = Enum.Material.Metal })
	ph(m, { Name = "Cap", Shape = Enum.PartType.Ball, Size = Vector3.new(0.8, 0.8, 0.8), CFrame = CFrame.new(0, 6, 0), Color = rgb(235, 190, 70), Material = Enum.Material.Metal })
	return m
end

-- Autos (Front -Z). Maße: Spielfigur ~5 Studs groß, Auto ~4,5 m -> ~13 Studs lang
local CARS = {
	CarHatch = { w = 6, h = 4.9, l = 12.5, color = rgb(235, 70, 70) },
	CarSedan = { w = 6.2, h = 4.9, l = 14, color = rgb(70, 130, 230) },
	CarVan = { w = 6.6, h = 6.2, l = 14, color = rgb(250, 205, 70), wheel = 2.3 },
	CarSUV = { w = 6.6, h = 5.4, l = 13.5, color = rgb(245, 245, 245), wheel = 2.3 },
}
WorldModels.CarTypes = { "CarHatch", "CarSedan", "CarVan", "CarSUV" }
for id, spec in pairs(CARS) do
	builders[id] = function()
		local m = newModel(id, spec.w, spec.l)
		collider(m, Vector3.new(spec.w, spec.h - 0.8, spec.l), CFrame.new(0, 0.8 + (spec.h - 0.8) / 2, 0))
		local bodyH = spec.h * 0.45
		ph(m, { Name = "Body", Size = Vector3.new(spec.w, bodyH, spec.l), CFrame = CFrame.new(0, 1 + bodyH / 2, 0), Color = spec.color })
		local cabinL = (id == "CarVan") and spec.l * 0.8 or spec.l * 0.55
		local cabinH = spec.h - 1 - bodyH
		ph(m, { Name = "Cabin", Size = Vector3.new(spec.w * 0.9, cabinH, cabinL), CFrame = CFrame.new(0, 1 + bodyH + cabinH / 2, (id == "CarVan") and spec.l * 0.08 or spec.l * 0.05), Color = rgb(170, 210, 235), Material = Enum.Material.Glass, Transparency = 0.2 })
		-- Räder als eigene Gruppen (WheelFL/FR/RL/RR, vorne = -Z), damit sie sich drehen können.
		-- "Chassis" ist die unsichtbare Radnabe (MeshLibrary schweißt die Rad-Meshes der Gruppe daran).
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local wheel = Instance.new("Model")
				wheel.Name = "Wheel" .. (sz < 0 and "F" or "R") .. (sx < 0 and "L" or "R")
				local radius = (spec.wheel or 2.2) / 2
				local center = CFrame.new(sx * (spec.w / 2 - 0.45), radius, sz * spec.l * 0.32)
				local hub = part(wheel, { Name = "Chassis", Size = Vector3.new(0.4, 0.4, 0.4), CFrame = center, Transparency = 1, CanCollide = false, CanQuery = false })
				wheel.PrimaryPart = hub
				ph(wheel, {
					Name = "Wheel",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.9, radius * 2, radius * 2),
					CFrame = center,
					Color = rgb(35, 35, 40),
				})
				wheel.Parent = m
			end
		end
		-- Sitze (unsichtbar; Einsteigen per ProximityPrompt, siehe CarService)
		local seatSize = Vector3.new(2, 0.4, 2)
		local drive = part(m, {
			Class = "VehicleSeat",
			Name = "DriveSeat",
			Size = seatSize,
			CFrame = CFrame.new(-1.3, 1.1, -0.05 * spec.l),
			Transparency = 1,
			CanCollide = false,
		})
		drive.MaxSpeed = 0
		drive.Torque = 0
		drive.HeadsUpDisplay = false
		for _, pos in ipairs({
			Vector3.new(1.3, 1.1, -0.05 * spec.l),
			Vector3.new(-1.3, 1.1, 0.25 * spec.l),
			Vector3.new(1.3, 1.1, 0.25 * spec.l),
		}) do
			part(m, { Class = "Seat", Name = "PassengerSeat", Size = seatSize, CFrame = CFrame.new(pos), Transparency = 1, CanCollide = false })
		end
		m:SetAttribute("CarWidth", spec.w)
		m:SetAttribute("CarLength", spec.l)
		return m
	end
end

-- Straßenlaterne: Mast 16 hoch, Arm 5 nach vorne (-Z)
builders.StreetLamp = function()
	local m = newModel("StreetLamp", 1.4, 1.4)
	local metal = rgb(70, 75, 85)
	collider(m, Vector3.new(0.7, 16, 0.7), CFrame.new(0, 8, 0))
	cyl(m, "Pole", CFrame.new(0, 8, 0), 0.5, 16, metal, Enum.Material.Metal)
	ph(m, { Name = "Arm", Size = Vector3.new(0.3, 0.3, 5), CFrame = CFrame.new(0, 15.8, -2.5), Color = metal, Material = Enum.Material.Metal })
	local head = ph(m, { Name = "Head", Size = Vector3.new(1.4, 0.5, 2.4), CFrame = CFrame.new(0, 15.5, -4.6), Color = rgb(255, 245, 200), Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Range = 24
	light.Brightness = 1.2
	light.Color = rgb(255, 235, 190)
	light.Parent = head
	head.Name = "Light" -- kein PH_: bleibt als Lichtquelle erhalten (Dress blendet es aus)
	return m
end

-- Berg: ~440 breit, ~260 hoch (Größe per ScaleTo variiert)
for _, v in ipairs({ "A", "B", "C" }) do
	local id = "Mountain" .. v
	builders[id] = function()
		local m = newModel(id, 440, 440)
		local rock = rgb(128, 118, 110)
		local peakH = (v == "A") and 260 or (v == "B") and 220 or 190
		ph(m, { Name = "Foot", Shape = Enum.PartType.Cylinder, Size = Vector3.new(60, 440, 440), CFrame = CFrame.new(0, 30, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = rgb(96, 150, 80), Material = Enum.Material.Grass })
		ph(m, { Name = "Mid", Class = "WedgePart", Size = Vector3.new(300, peakH - 40, 150), CFrame = CFrame.new(0, 60 + (peakH - 60) / 2 - 10, -75), Color = rock, Material = Enum.Material.Rock })
		ph(m, { Name = "Mid2", Class = "WedgePart", Size = Vector3.new(300, peakH - 40, 150), CFrame = CFrame.new(0, 60 + (peakH - 60) / 2 - 10, 75) * CFrame.Angles(0, math.pi, 0), Color = rock, Material = Enum.Material.Rock })
		ph(m, { Name = "Snow", Shape = Enum.PartType.Ball, Size = Vector3.new(70, 50, 70), CFrame = CFrame.new(0, peakH - 25, 0), Color = rgb(245, 248, 252), Material = Enum.Material.Snow })
		return m
	end
end

-- Tunnelportal: Öffnung für die ganze Straße (40 breit), Felsen drumherum. Front -Z = Öffnung
builders.TunnelPortal = function()
	local m = newModel("TunnelPortal", 70, 30)
	local concrete = rgb(185, 180, 170)
	-- Rückwand (dunkel) und Seiten, damit man nicht hindurchgehen kann
	collider(m, Vector3.new(70, 44, 4), CFrame.new(0, 22, 12))
	ph(m, { Name = "Dark", Size = Vector3.new(40, 22, 1), CFrame = CFrame.new(0, 11, 8), Color = rgb(15, 15, 18) })
	ph(m, { Name = "Left", Size = Vector3.new(15, 30, 30), CFrame = CFrame.new(-27.5, 15, 0), Color = concrete, Material = Enum.Material.Concrete })
	ph(m, { Name = "Right", Size = Vector3.new(15, 30, 30), CFrame = CFrame.new(27.5, 15, 0), Color = concrete, Material = Enum.Material.Concrete })
	ph(m, { Name = "Top", Size = Vector3.new(70, 14, 30), CFrame = CFrame.new(0, 29, 0), Color = concrete, Material = Enum.Material.Concrete })
	ph(m, { Name = "Rock", Size = Vector3.new(90, 26, 34), CFrame = CFrame.new(0, 47, 4), Color = rgb(128, 118, 110), Material = Enum.Material.Rock })
	return m
end

-- Tour-Bus (offener Ausflugsbus), 8 breit, 30 lang, Front -Z. Sitze "BusSeat" für die Kamera
builders.TourBus = function()
	local m = newModel("TourBus", 8, 30)
	local yellow = rgb(255, 205, 60)
	ph(m, { Name = "Chassis", Size = Vector3.new(8, 4, 30), CFrame = CFrame.new(0, 3, 0), Color = yellow })
	ph(m, { Name = "Stripe", Size = Vector3.new(8.1, 0.8, 30.1), CFrame = CFrame.new(0, 3.6, 0), Color = rgb(240, 80, 80) })
	ph(m, { Name = "Front", Size = Vector3.new(8, 4, 4), CFrame = CFrame.new(0, 7, -13), Color = yellow })
	ph(m, { Name = "Glass", Size = Vector3.new(7.6, 2.6, 0.2), CFrame = CFrame.new(0, 7.4, -15.05), Color = rgb(170, 210, 235), Material = Enum.Material.Glass, Transparency = 0.3 })
	ph(m, { Name = "Roof", Size = Vector3.new(8.4, 0.4, 26), CFrame = CFrame.new(0, 11, 1), Color = rgb(240, 80, 80) })
	for _, sx in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -10, 0, 12 }) do
			ph(m, { Name = "Pole", Size = Vector3.new(0.3, 6, 0.3), CFrame = CFrame.new(sx * 3.8, 8, z), Color = rgb(240, 240, 240), Material = Enum.Material.Metal })
		end
		for _, z in ipairs({ -9, 10 }) do
			ph(m, { Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 3, 3), CFrame = CFrame.new(sx * 3.6, 1.5, z), Color = rgb(35, 35, 40) })
		end
	end
	for i = 0, 4 do
		ph(m, { Name = "Bench", Size = Vector3.new(7, 1.2, 1.6), CFrame = CFrame.new(0, 5.6, -6 + i * 4), Color = rgb(70, 140, 230) })
	end
	-- Kamera-/Sitzpunkt hinten oben
	part(m, { Name = "ViewPoint", Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(0, 9, 8), Transparency = 1, CanCollide = false, CanQuery = false })
	return m
end

-- Haltestelle mit Dach, 14 breit, Front -Z (zur Straße)
builders.BusStop = function()
	local m = newModel("BusStop", 14, 6)
	local metal = rgb(70, 75, 85)
	collider(m, Vector3.new(14, 9, 0.4), CFrame.new(0, 4.5, 2.6))
	ph(m, { Name = "Roof", Size = Vector3.new(15, 0.5, 6.5), CFrame = CFrame.new(0, 9.25, 0), Color = rgb(240, 80, 80) })
	ph(m, { Name = "Back", Size = Vector3.new(14, 7.5, 0.2), CFrame = CFrame.new(0, 4.75, 2.6), Color = rgb(190, 225, 245), Material = Enum.Material.Glass, Transparency = 0.4 })
	for _, sx in ipairs({ -1, 1 }) do
		ph(m, { Name = "Post", Size = Vector3.new(0.4, 9, 0.4), CFrame = CFrame.new(sx * 6.8, 4.5, 2.6), Color = metal, Material = Enum.Material.Metal })
	end
	ph(m, { Name = "Seat", Size = Vector3.new(9, 0.4, 1.6), CFrame = CFrame.new(0, 2, 1.6), Color = rgb(181, 128, 80), Material = Enum.Material.WoodPlanks })
	part(m, { Name = "Board", Size = Vector3.new(6, 2.4, 0.3), CFrame = CFrame.new(0, 11.2, 0), Color = rgb(60, 140, 230) })
	return m
end

-- Besucherzentrum, 80 breit, 40 tief, Eingang vorne (-Z)
builders.VisitorCenter = function()
	local m = newModel("VisitorCenter", 80, 40)
	collider(m, Vector3.new(80, 26, 30), CFrame.new(0, 13, 5))
	ph(m, { Name = "Walls", Size = Vector3.new(80, 24, 30), CFrame = CFrame.new(0, 12, 5), Color = rgb(255, 240, 210) })
	ph(m, { Name = "Glass", Size = Vector3.new(50, 14, 0.4), CFrame = CFrame.new(0, 8, -10.2), Color = rgb(170, 210, 235), Material = Enum.Material.Glass, Transparency = 0.25 })
	ph(m, { Name = "Roof", Size = Vector3.new(86, 2, 36), CFrame = CFrame.new(0, 25, 4), Color = rgb(239, 71, 76) })
	ph(m, { Name = "Canopy", Size = Vector3.new(30, 1, 10), CFrame = CFrame.new(0, 16, -15), Color = rgb(66, 150, 245) })
	part(m, { Name = "Board", Size = Vector3.new(40, 6, 0.4), CFrame = CFrame.new(0, 20, -10.5), Color = rgb(66, 150, 245) })
	return m
end

-- "Zu verkaufen"-Schild, 6 breit, 8 hoch. Text auf "Board" (Vorderseite -Z)
builders.ForSaleSign = function()
	local m = newModel("ForSaleSign", 6, 1)
	collider(m, Vector3.new(6.4, 8, 0.6), CFrame.new(0, 4, 0))
	for _, sx in ipairs({ -1, 1 }) do
		ph(m, { Name = "Leg", Size = Vector3.new(0.4, 5, 0.4), CFrame = CFrame.new(sx * 2.4, 2.5, 0.1), Color = rgb(140, 90, 55), Material = Enum.Material.Wood })
	end
	part(m, { Name = "Board", Size = Vector3.new(6.4, 3.8, 0.3), CFrame = CFrame.new(0, 5.6, 0), Color = rgb(255, 245, 225), CanCollide = false })
	return m
end

-- Weltkarten-Tafel am Platz, 24 breit, 14 hoch. Karte auf "Screen" (Vorderseite -Z)
builders.MapBoard = function()
	local m = newModel("MapBoard", 24, 2)
	collider(m, Vector3.new(24, 14, 1), CFrame.new(0, 7, 0))
	for _, sx in ipairs({ -1, 1 }) do
		ph(m, { Name = "Leg", Size = Vector3.new(0.8, 14, 0.8), CFrame = CFrame.new(sx * 11.6, 7, 0.3), Color = rgb(140, 90, 55), Material = Enum.Material.Wood })
	end
	ph(m, { Name = "Roof", Size = Vector3.new(26, 0.6, 3), CFrame = CFrame.new(0, 14.3, 0), Color = rgb(239, 71, 76) })
	part(m, { Name = "Screen", Size = Vector3.new(22, 11, 0.3), CFrame = CFrame.new(0, 7.8, -0.1), Color = rgb(255, 245, 225), CanCollide = false })
	return m
end

-- Länge eines Modells entlang X strecken (Zaunfelder an krummen Kanten)
function WorldModels.StretchX(model, factor)
	if math.abs(factor - 1) < 0.001 then
		return
	end
	local pivot = model:GetPivot()
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(p.CFrame)
			local axis = p.CFrame:VectorToObjectSpace(pivot.XVector)
			local s = p.Size
			p.Size = Vector3.new(
				s.X * (1 + (factor - 1) * math.abs(axis.X)),
				s.Y * (1 + (factor - 1) * math.abs(axis.Y)),
				s.Z * (1 + (factor - 1) * math.abs(axis.Z))
			)
			p.CFrame = pivot * CFrame.new(rel.Position.X * factor, rel.Position.Y, rel.Position.Z) * rel.Rotation
		end
	end
end

function WorldModels.Has(id)
	return builders[id] ~= nil
end

-- Modell bauen; mit Blender-Mesh, wenn vorhanden (Platzhalter-Optik wird dann entfernt)
function WorldModels.Build(id)
	local builder = builders[id]
	assert(builder, "WorldModels: unbekanntes Modell " .. tostring(id))
	local model = builder()
	if MeshLibrary.Dress(model, id) then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Name:sub(1, 3) == "PH_" then
				d:Destroy()
			end
		end
		-- Mesh-Teile sind reine Optik: Kollision machen die Collider
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "Collider" then
				d.CanCollide = false
			end
		end
	end
	return model
end

return WorldModels
