--[[
	Baut alle Platzhalter-Modelle aus einfachen Roblox-Parts (bunter Spielzeug-Look, Low-Poly).
	Jedes Modell wird um den Ursprung gebaut: Mitte der Grundfläche auf Bodenhöhe, Vorderseite = lokale +Z.
	PrimaryPart ist immer "Base" (unsichtbar, so groß wie die Grundfläche) -> zum Anklicken und Platzieren.

	Animierte Teile sind Unter-Modelle mit eigenem PrimaryPart "Pivot" (Drehpunkt).
	Sitze tragen das Attribut RideSeat = true und haben CanTouch = false
	(man setzt sich nur über das Einsteigen, nicht durch Berühren).
	Sind die detaillierten Blender-Modelle hochgeladen (siehe AssetIds / MeshLibrary), werden sie
	automatisch über die Platzhalter gelegt; die Platzhalter-Teile bleiben unsichtbar für Sitze, Kollision usw.
]]

local Catalog = require(script.Parent.Catalog)
local Config = require(script.Parent.Config)
local CoasterTrack = require(script.Parent.CoasterTrack)
local SlideTrack = require(script.Parent.SlideTrack)
local FlumeTrack = require(script.Parent.FlumeTrack)
local KartTrack = require(script.Parent.KartTrack)
local MeshLibrary = require(script.Parent.MeshLibrary)

local ModelFactory = {}

local CELL = Config.CELL

-- Farbpalette (Spielzeug-Look)
local C = {
	red = Color3.fromRGB(239, 71, 76),
	orange = Color3.fromRGB(255, 150, 60),
	yellow = Color3.fromRGB(255, 214, 72),
	lime = Color3.fromRGB(150, 220, 90),
	green = Color3.fromRGB(76, 175, 80),
	darkGreen = Color3.fromRGB(46, 125, 50),
	teal = Color3.fromRGB(56, 200, 190),
	blue = Color3.fromRGB(66, 150, 245),
	purple = Color3.fromRGB(160, 100, 230),
	pink = Color3.fromRGB(255, 130, 190),
	white = Color3.fromRGB(250, 250, 250),
	cream = Color3.fromRGB(255, 240, 210),
	brown = Color3.fromRGB(140, 90, 55),
	wood = Color3.fromRGB(181, 128, 80),
	grey = Color3.fromRGB(160, 160, 170),
	dark = Color3.fromRGB(60, 60, 70),
	black = Color3.fromRGB(30, 30, 35),
	rock = Color3.fromRGB(80, 55, 50),
	lava = Color3.fromRGB(255, 90, 20),
}
ModelFactory.Colors = C

local RAINBOW = { C.red, C.orange, C.yellow, C.lime, C.teal, C.blue, C.purple, C.pink }

local function part(parent, props)
	local className = props.Class or "Part"
	local p = Instance.new(className)
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		if key ~= "Class" and key ~= "Shape" then
			p[key] = value
		end
	end
	p.Parent = parent
	return p
end

-- Zylinder aufrecht (Roblox-Zylinder liegen entlang X)
local function upright(x, y, z)
	return CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.pi / 2)
end

local function cylinder(parent, cf, diameter, height, color, extra)
	local props = {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = cf * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return part(parent, props)
end

local function ball(parent, pos, diameter, color, extra)
	local props = {
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(diameter, diameter, diameter),
		CFrame = CFrame.new(pos),
		Color = color,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return part(parent, props)
end

-- Balken zwischen zwei Punkten
local function beam(parent, a, b, thickness, color, extra)
	local length = (b - a).Magnitude
	local props = {
		Size = Vector3.new(thickness, thickness, length),
		CFrame = CFrame.lookAt((a + b) / 2, b),
		Color = color,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return part(parent, props)
end

local function seat(parent, cf, color)
	local s = part(parent, {
		Class = "Seat",
		Name = "Seat",
		Size = Vector3.new(1.6, 0.4, 1.6),
		CFrame = cf,
		Color = color or C.red,
		CanTouch = false,
	})
	s:SetAttribute("RideSeat", true)
	return s
end

local function subModel(parent, name, pivotCF)
	local m = Instance.new("Model")
	m.Name = name
	local pivot = part(m, {
		Name = "Pivot",
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = pivotCF,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	m.PrimaryPart = pivot
	m.Parent = parent
	return m
end

local function newModel(itemId)
	local item = Catalog.Get(itemId)
	local model = Instance.new("Model")
	model.Name = itemId
	local w, d = item.size[1] * CELL, item.size[2] * CELL
	local base = part(model, {
		Name = "Base",
		Size = Vector3.new(w, 0.2, d),
		CFrame = CFrame.new(0, 0.1, 0),
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
	})
	model.PrimaryPart = base
	return model, w, d
end

local function iconBillboard(parent, text, height)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Icon"
	bb.Size = UDim2.new(4, 0, 4, 0)
	bb.StudsOffset = Vector3.new(0, height or 3, 0)
	bb.MaxDistance = 120
	bb.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Parent = bb
	bb.Parent = parent
	return bb
end

-- Beschriftbares Schild (Name wird vom Server gesetzt)
local function nameGui(signPart)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "NameSign"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, -10, 1, -6)
		label.Position = UDim2.new(0, 5, 0, 3)
		label.Text = ""
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextStrokeTransparency = 0.3
		label.Parent = gui
		gui.Parent = signPart
	end
end
ModelFactory.NameGui = nameGui

-- Einstiegspfosten mit Schild (dort erscheint der "Einsteigen"-Knopf)
local function entrancePost(model, x, z, icon, color)
	local post = part(model, {
		Name = "EntrancePost",
		Size = Vector3.new(0.6, 4, 0.6),
		CFrame = CFrame.new(x, 2, z),
		Color = C.white,
	})
	local sign = part(model, {
		Name = "EntranceSign",
		Size = Vector3.new(5.4, 1.5, 0.3),
		CFrame = CFrame.new(x, 4.6, z),
		Color = color or C.yellow,
	})
	nameGui(sign)
	iconBillboard(post, icon, 5.2)
	return post
end

---------------------------------------------------------------------------
-- Wege
---------------------------------------------------------------------------
local function buildPath(itemId, color, material)
	local model = newModel(itemId)
	part(model, {
		Name = "Tile",
		Size = Vector3.new(CELL, 0.3, CELL),
		CFrame = CFrame.new(0, 0.15, 0),
		Color = color,
		Material = material,
	})
	return model
end

---------------------------------------------------------------------------
-- Deko
---------------------------------------------------------------------------
local builders = {}

builders.PathPaved = function()
	return buildPath("PathPaved", Color3.fromRGB(205, 190, 175), Enum.Material.SmoothPlastic)
end
builders.PathGravel = function()
	return buildPath("PathGravel", Color3.fromRGB(230, 220, 195), Enum.Material.Sand)
end
builders.PathWood = function()
	return buildPath("PathWood", C.wood, Enum.Material.WoodPlanks)
end

local function tile(model, color, material)
	return part(model, {
		Name = "Tile",
		Size = Vector3.new(CELL, 0.3, CELL),
		CFrame = CFrame.new(0, 0.15, 0),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	})
end

local function inlay(model, size, x, z, color, extra)
	local props = { Size = Vector3.new(size.X, 0.06, size.Y), CFrame = CFrame.new(x, 0.32, z), Color = color, CanCollide = false }
	for k, v in pairs(extra or {}) do
		props[k] = v
	end
	return part(model, props)
end

local function disc(model, diameter, color, y, extra)
	return cylinder(model, CFrame.new(0, y or 0.32, 0), diameter, 0.06, color, extra)
end

builders.PathCobble = function()
	local model = newModel("PathCobble")
	tile(model, Color3.fromRGB(120, 120, 130), Enum.Material.Slate)
	local stones = { { -1, -1, 1.7 }, { 1, -1, 1.5 }, { -1, 1, 1.5 }, { 1, 1, 1.7 }, { 0, 0, 1.2 } }
	local shades = { Color3.fromRGB(175, 170, 165), Color3.fromRGB(150, 145, 140), Color3.fromRGB(190, 185, 175) }
	for i, st in ipairs(stones) do
		local p = cylinder(model, CFrame.new(st[1], 0.32, st[2]), st[3], 0.08, shades[(i % 3) + 1])
		p.CanCollide = false
	end
	return model
end

builders.PathBrick = function()
	local model = newModel("PathBrick")
	tile(model, Color3.fromRGB(230, 215, 200))
	local brick = Color3.fromRGB(200, 90, 70)
	local brick2 = Color3.fromRGB(180, 75, 60)
	for row = 0, 3 do
		local z = -1.5 + row
		if row % 2 == 0 then
			inlay(model, Vector2.new(1.85, 0.85), -1, z, brick)
			inlay(model, Vector2.new(1.85, 0.85), 1, z, brick2)
		else
			inlay(model, Vector2.new(0.9, 0.85), -1.5, z, brick2)
			inlay(model, Vector2.new(1.85, 0.85), 0, z, brick)
			inlay(model, Vector2.new(0.9, 0.85), 1.5, z, brick2)
		end
	end
	return model
end

builders.PathChecker = function()
	local model = newModel("PathChecker")
	tile(model, C.white)
	inlay(model, Vector2.new(2, 2), -1, -1, C.pink)
	inlay(model, Vector2.new(2, 2), 1, 1, C.pink)
	return model
end

builders.PathMarble = function()
	local model = newModel("PathMarble")
	tile(model, Color3.fromRGB(240, 240, 245), Enum.Material.Marble)
	disc(model, 3.4, C.blue, 0.32, { Material = Enum.Material.Marble, CanCollide = false })
	disc(model, 2.2, C.white, 0.35, { Material = Enum.Material.Marble, CanCollide = false })
	local d = inlay(model, Vector2.new(1.1, 1.1), 0, 0, C.yellow, { Material = Enum.Material.Marble })
	d.CFrame = CFrame.new(0, 0.38, 0) * CFrame.Angles(0, math.pi / 4, 0)
	return model
end

builders.PathRainbow = function()
	local model = newModel("PathRainbow")
	tile(model, C.white)
	local colors = { C.red, C.orange, C.yellow, C.lime, C.blue, C.purple }
	for i, color in ipairs(colors) do
		inlay(model, Vector2.new(4 / 6, 4), -2 + (i - 0.5) * 4 / 6, 0, color)
	end
	return model
end

builders.PathStar = function()
	local model = newModel("PathStar")
	tile(model, Color3.fromRGB(45, 50, 110))
	local a = inlay(model, Vector2.new(2.2, 2.2), 0, 0, C.yellow, { Material = Enum.Material.Neon })
	local b = inlay(model, Vector2.new(2.2, 2.2), 0, 0, C.yellow, { Material = Enum.Material.Neon })
	b.CFrame = CFrame.new(0, 0.33, 0) * CFrame.Angles(0, math.pi / 4, 0)
	a.CFrame = CFrame.new(0, 0.32, 0)
	return model
end

builders.PathCandy = function()
	local model = newModel("PathCandy")
	tile(model, Color3.fromRGB(190, 245, 225))
	local dots = { { -1, -1, C.pink }, { 1, -1, C.yellow }, { -1, 1, C.purple }, { 1, 1, C.pink }, { 0, 0, C.white } }
	for _, dot in ipairs(dots) do
		local p = cylinder(model, CFrame.new(dot[1], 0.32, dot[2]), 1.3, 0.06, dot[3])
		p.CanCollide = false
	end
	return model
end

builders.TreeGiant = function()
	local model = newModel("TreeGiant")
	cylinder(model, CFrame.new(0, 5, 0), 2.4, 10, C.brown)
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.4
		local root = part(model, { Size = Vector3.new(0.9, 0.9, 3), Color = C.brown })
		root.CFrame = CFrame.new(math.cos(a) * 1.4, 0.4, math.sin(a) * 1.4) * CFrame.Angles(0, -a + math.pi / 2, 0)
	end
	ball(model, Vector3.new(0, 14, 0), 11, C.green)
	ball(model, Vector3.new(3.5, 12, 1.5), 7, C.lime)
	ball(model, Vector3.new(-3.2, 12.5, -1.5), 7.5, C.darkGreen)
	ball(model, Vector3.new(0.5, 18, -0.5), 6, C.lime)
	return model
end

builders.TreeOak = function()
	local model = newModel("TreeOak")
	cylinder(model, CFrame.new(0, 2, 0), 0.9, 4, C.brown)
	ball(model, Vector3.new(0, 5.5, 0), 4.6, C.green)
	ball(model, Vector3.new(0.9, 6.6, 0.4), 3, C.lime)
	return model
end

builders.TreePine = function()
	local model = newModel("TreePine")
	cylinder(model, CFrame.new(0, 1.5, 0), 0.8, 3, C.brown)
	cylinder(model, CFrame.new(0, 3.5, 0), 3.8, 1.6, C.darkGreen)
	cylinder(model, CFrame.new(0, 5, 0), 2.8, 1.5, C.darkGreen)
	cylinder(model, CFrame.new(0, 6.4, 0), 1.7, 1.4, C.darkGreen)
	return model
end

builders.TreePalm = function()
	local model = newModel("TreePalm")
	for i = 0, 3 do
		cylinder(model, CFrame.new(i * 0.15, 1 + i * 1.6, 0), 0.8 - i * 0.08, 1.7, C.wood)
	end
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		local leaf = part(model, {
			Size = Vector3.new(0.9, 0.2, 3),
			Color = C.lime,
		})
		leaf.CFrame = CFrame.new(0.5, 7, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -1.4) * CFrame.Angles(math.rad(-20), 0, 0)
	end
	ball(model, Vector3.new(0.5, 6.7, 0), 0.9, C.brown)
	return model
end

builders.TreeCherry = function()
	local model = newModel("TreeCherry")
	cylinder(model, CFrame.new(0, 2, 0), 0.8, 4, C.brown)
	ball(model, Vector3.new(0, 5.2, 0), 4.2, C.pink)
	ball(model, Vector3.new(-1, 6, 0.6), 2.8, Color3.fromRGB(255, 180, 215))
	ball(model, Vector3.new(1, 5.8, -0.6), 2.6, Color3.fromRGB(255, 160, 205))
	return model
end

-- Randstücke als Untermodelle (EdgeXn/EdgeXp/EdgeZn/EdgeZp bzw. RailXn/RailXp):
-- liegen gleiche Bauteile nebeneinander, blendet der Server die gemeinsamen Ränder aus -> ein großes Element
local function edgeGroup(model, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = model
	return m
end

builders.Hedge = function()
	local model = newModel("Hedge")
	-- Kern füllt das ganze Feld (nebeneinander keine Lücke);
	-- die abgerundeten Kanten (Edge*) verschwinden, wenn Hecken aneinander stehen -> eine lange Hecke
	part(model, { Name = "HedgeCore", Size = Vector3.new(4, 3.2, 4), CFrame = CFrame.new(0, 1.6, 0), Color = C.darkGreen })
	part(model, { Size = Vector3.new(4, 0.3, 4), CFrame = CFrame.new(0, 3.3, 0), Color = C.green })
	for _, e in ipairs({ { "EdgeXn", -1, 0 }, { "EdgeXp", 1, 0 }, { "EdgeZn", 0, -1 }, { "EdgeZp", 0, 1 } }) do
		local g = edgeGroup(model, e[1])
		local along = (e[2] ~= 0) and CFrame.Angles(0, math.pi / 2, 0) or CFrame.new()
		local cap = part(g, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 0.9, 0.9), Color = C.green })
		cap.CFrame = CFrame.new(e[2] * 1.75, 3.3, e[3] * 1.75) * along
	end
	return model
end

builders.FlowerBed = function()
	local model = newModel("FlowerBed")
	-- Erde füllt das ganze Feld, damit nebeneinander gebaute Beete nahtlos verschmelzen
	part(model, { Name = "Soil", Size = Vector3.new(4, 0.5, 4), CFrame = CFrame.new(0, 0.25, 0), Color = C.brown })
	local stone = Color3.fromRGB(205, 195, 180)
	for _, e in ipairs({
		{ "EdgeXn", Vector3.new(0.35, 0.7, 4), Vector3.new(-1.825, 0.35, 0) },
		{ "EdgeXp", Vector3.new(0.35, 0.7, 4), Vector3.new(1.825, 0.35, 0) },
		{ "EdgeZn", Vector3.new(4, 0.7, 0.35), Vector3.new(0, 0.35, -1.825) },
		{ "EdgeZp", Vector3.new(4, 0.7, 0.35), Vector3.new(0, 0.35, 1.825) },
	}) do
		part(edgeGroup(model, e[1]), { Size = e[2], CFrame = CFrame.new(e[3]), Color = stone })
	end
	local colors = { C.red, C.yellow, C.pink, C.purple, C.white, C.orange }
	local i = 1
	for x = -1, 1 do
		for z = -1, 1 do
			ball(model, Vector3.new(x * 1, 0.9, z * 1), 0.8, colors[(i % #colors) + 1])
			i = i + 1
		end
	end
	return model
end

builders.Bench = function()
	local model = newModel("Bench")
	part(model, { Size = Vector3.new(3.4, 0.3, 1.2), CFrame = CFrame.new(0, 1.2, 0.2), Color = C.wood })
	part(model, { Size = Vector3.new(3.4, 1.2, 0.25), CFrame = CFrame.new(0, 1.9, -0.45), Color = C.wood })
	for _, x in ipairs({ -1.4, 1.4 }) do
		part(model, { Size = Vector3.new(0.3, 1.1, 1), CFrame = CFrame.new(x, 0.55, 0.1), Color = C.dark })
	end
	return model
end

builders.JanitorHut = function()
	local model = newModel("JanitorHut")
	part(model, { Size = Vector3.new(7, 0.4, 7), CFrame = CFrame.new(0, 0.2, 0), Color = C.cream })
	part(model, { Size = Vector3.new(5.6, 4.2, 4.6), CFrame = CFrame.new(0, 2.5, -0.6), Color = C.teal })
	-- Pultdach
	local roof = part(model, { Size = Vector3.new(6.4, 0.4, 5.6), Color = C.orange })
	roof.CFrame = CFrame.new(0, 4.9, -0.6) * CFrame.Angles(math.rad(-10), 0, 0)
	-- Tür und Fenster
	part(model, { Size = Vector3.new(1.6, 3, 0.2), CFrame = CFrame.new(-1.2, 1.9, 1.7), Color = C.wood })
	part(model, { Size = Vector3.new(1.4, 1.2, 0.2), CFrame = CFrame.new(1.4, 2.8, 1.7), Color = Color3.fromRGB(200, 235, 255), Material = Enum.Material.Glass, Transparency = 0.2 })
	-- Besen an der Wand
	part(model, { Size = Vector3.new(0.2, 3.6, 0.2), CFrame = CFrame.new(2.4, 2.2, 2.2) * CFrame.Angles(0, 0, math.rad(-8)), Color = C.wood })
	part(model, { Size = Vector3.new(1, 0.6, 0.4), CFrame = CFrame.new(2.6, 0.6, 2.2), Color = C.yellow })
	-- Mülltonnen daneben
	cylinder(model, CFrame.new(-3, 0.9, 2.6), 1.2, 1.4, C.green)
	cylinder(model, CFrame.new(-3, 1.7, 2.6), 1.3, 0.2, C.darkGreen)
	local sign = part(model, { Name = "Sign", Size = Vector3.new(3, 0.9, 0.2), CFrame = CFrame.new(0, 4.1, 1.75), Color = C.white })
	iconBillboard(sign, "🧹", 2.2)
	return model
end

builders.Bin = function()
	local model = newModel("Bin")
	cylinder(model, CFrame.new(0, 0.9, 0), 1.4, 1.8, C.green)
	-- Deckel als Untermodell mit Scharnier hinten oben (klappt beim Einwerfen nach hinten auf)
	local lid = Instance.new("Model")
	lid.Name = "Lid"
	local hinge = part(lid, {
		Name = "Joint", Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(0, 2.0, -0.75),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false,
	})
	lid.PrimaryPart = hinge
	cylinder(lid, CFrame.new(0, 1.9, 0), 1.6, 0.25, C.darkGreen)
	ball(lid, Vector3.new(0, 2.05, 0.5), 0.3, C.darkGreen) -- Griff
	lid.Parent = model
	return model
end

builders.Lamp = function()
	local model = newModel("Lamp")
	cylinder(model, CFrame.new(0, 2.5, 0), 0.35, 5, C.dark)
	local bulb = ball(model, Vector3.new(0, 5.3, 0), 1.1, C.yellow, { Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Range = 14
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(255, 220, 150)
	light.Parent = bulb
	cylinder(model, CFrame.new(0, 0.15, 0), 1.2, 0.3, C.dark)
	return model
end

builders.Fountain = function()
	local model = newModel("Fountain")
	cylinder(model, CFrame.new(0, 0.6, 0), 7.2, 1.2, C.grey)
	cylinder(model, CFrame.new(0, 1.05, 0), 6.4, 0.3, C.blue, { Transparency = 0.25, Material = Enum.Material.Glass })
	cylinder(model, CFrame.new(0, 2, 0), 0.9, 2.4, C.grey)
	cylinder(model, CFrame.new(0, 3.2, 0), 2.6, 0.4, C.grey)
	local top = ball(model, Vector3.new(0, 3.7, 0), 0.8, C.blue, { Material = Enum.Material.Glass, Transparency = 0.2 })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(180, 220, 255))
	emitter.Size = NumberSequence.new(0.4, 0.1)
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.Lifetime = NumberRange.new(0.8, 1.1)
	emitter.Speed = NumberRange.new(8, 10)
	emitter.SpreadAngle = Vector2.new(18, 18)
	emitter.Acceleration = Vector3.new(0, -25, 0)
	emitter.Rate = 40
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = top
	return model
end

---------------------------------------------------------------------------
-- Stände (2 x 2 Felder)
---------------------------------------------------------------------------
local function buildStall(itemId, main, stripe, icon, propBuilder)
	local model = newModel(itemId)
	-- Offene Bude (innen steht ein Verkäufer)
	part(model, { Name = "StallFloor", Size = Vector3.new(6, 0.4, 4.6), CFrame = CFrame.new(0, 0.2, -0.9), Color = C.cream })
	part(model, { Size = Vector3.new(6, 6, 0.3), CFrame = CFrame.new(0, 3, -3.05), Color = main })
	for _, x in ipairs({ -2.85, 2.85 }) do
		part(model, { Size = Vector3.new(0.3, 6, 4.6), CFrame = CFrame.new(x, 3, -0.9), Color = main })
	end
	-- Regal hinten
	part(model, { Size = Vector3.new(4.6, 0.25, 0.8), CFrame = CFrame.new(0, 3.6, -2.6), Color = C.wood })
	for i = 0, 3 do
		ball(model, Vector3.new(-1.6 + i * 1.05, 4, -2.6), 0.6, RAINBOW[(i % #RAINBOW) + 1])
	end
	-- Theke
	part(model, { Name = "Counter", Size = Vector3.new(6.4, 0.4, 1.4), CFrame = CFrame.new(0, 3.1, 1.6), Color = C.white })
	part(model, { Size = Vector3.new(6, 2.9, 0.3), CFrame = CFrame.new(0, 1.45, 1.2), Color = main })
	-- Pfosten
	for _, x in ipairs({ -2.9, 2.9 }) do
		part(model, { Size = Vector3.new(0.3, 3, 0.3), CFrame = CFrame.new(x, 4.8, 1.9), Color = C.white })
	end
	part(model, { Size = Vector3.new(6.4, 0.6, 5.2), CFrame = CFrame.new(0, 6.3, -0.8), Color = main })
	-- Gestreiftes Vordach
	for i = 0, 5 do
		local color = (i % 2 == 0) and stripe or C.white
		local awning = part(model, { Size = Vector3.new(1.1, 0.25, 3), Color = color })
		awning.CFrame = CFrame.new(-2.75 + i * 1.1, 6.4, 2.6) * CFrame.Angles(math.rad(-15), 0, 0)
	end
	local sign = part(model, { Name = "Sign", Size = Vector3.new(6, 1.6, 0.3), CFrame = CFrame.new(0, 7.6, 1.2), Color = stripe })
	nameGui(sign)
	iconBillboard(sign, icon, 2.2)
	if propBuilder then
		propBuilder(model)
	end
	return model
end

builders.SnackStall = function()
	return buildStall("SnackStall", C.red, C.yellow, "🍟", function(model)
		part(model, { Size = Vector3.new(1.8, 1.6, 1.2), CFrame = CFrame.new(-2, 8.4, -1), Color = C.red })
		for i = 0, 3 do
			part(model, { Size = Vector3.new(0.25, 1.2, 0.25), CFrame = CFrame.new(-2.6 + i * 0.4, 9.6, -1), Color = C.yellow })
		end
	end)
end

builders.IceCream = function()
	return buildStall("IceCream", C.pink, C.teal, "🍦", function(model)
		local cone = part(model, { Class = "WedgePart", Size = Vector3.new(1, 1.6, 1), Color = C.wood })
		cone.CFrame = CFrame.new(-2, 8.6, -1) * CFrame.Angles(math.pi, 0, 0)
		ball(model, Vector3.new(-2, 9.7, -1), 1.5, C.cream)
		ball(model, Vector3.new(-2, 10.5, -1), 1.1, C.pink)
	end)
end

builders.Lemonade = function()
	return buildStall("Lemonade", C.yellow, C.lime, "🍋", function(model)
		ball(model, Vector3.new(-2, 8.6, -1), 1.8, C.yellow)
		part(model, { Size = Vector3.new(0.3, 0.6, 0.3), CFrame = CFrame.new(-2, 9.6, -1), Color = C.green })
	end)
end


builders.Burger = function()
	return buildStall("Burger", C.orange, C.red, "🍔", function(model)
		-- Riesen-Burger auf dem Dach
		cylinder(model, CFrame.new(-1.8, 7.0, -1), 2.4, 0.5, C.wood)
		cylinder(model, CFrame.new(-1.8, 7.4, -1), 2.6, 0.3, C.green)
		cylinder(model, CFrame.new(-1.8, 7.75, -1), 2.4, 0.45, C.brown)
		cylinder(model, CFrame.new(-1.8, 8.05, -1), 2.5, 0.2, C.yellow)
		ball(model, Vector3.new(-1.8, 8.4, -1), 2.4, C.wood)
	end)
end

builders.Currywurst = function()
	return buildStall("Currywurst", C.red, C.yellow, "🌭", function(model)
		-- Schale mit Currywurst und Pommespiekser
		part(model, { Size = Vector3.new(2.6, 0.5, 1.4), CFrame = CFrame.new(-1.8, 6.9, -1), Color = C.white })
		for i = 0, 3 do
			part(model, { Size = Vector3.new(0.5, 0.45, 0.8), CFrame = CFrame.new(-2.7 + i * 0.6, 7.35, -1), Color = C.brown })
		end
		part(model, { Size = Vector3.new(2.2, 0.15, 0.7), CFrame = CFrame.new(-1.8, 7.6, -1), Color = C.lava })
		part(model, { Size = Vector3.new(0.1, 0.9, 0.1), CFrame = CFrame.new(-1, 7.9, -1) * CFrame.Angles(0, 0, math.rad(-20)), Color = C.red })
	end)
end

builders.Pizza = function()
	return buildStall("Pizza", C.green, C.red, "🍕", function(model)
		local slice = part(model, { Class = "WedgePart", Size = Vector3.new(0.3, 2.4, 2.6), Color = C.yellow })
		slice.CFrame = CFrame.new(-1.8, 8.1, -1) * CFrame.Angles(0, math.pi / 2, 0)
		for _, off in ipairs({ { 0.1, 0.4 }, { 0.15, -0.3 }, { 0.15, 0.1 } }) do
			cylinder(model, CFrame.new(-1.8 + off[2], 7.7 + off[1] * 4, -0.85) * CFrame.Angles(math.pi / 2, 0, 0), 0.45, 0.1, C.red)
		end
	end)
end

builders.Popcorn = function()
	return buildStall("Popcorn", C.red, C.white, "🍿", function(model)
		cylinder(model, CFrame.new(-1.8, 7.6, -1), 1.8, 1.8, C.red)
		for i = 0, 6 do
			local a = i / 7 * math.pi * 2
			ball(model, Vector3.new(-1.8 + math.cos(a) * 0.55, 8.7 + (i % 2) * 0.2, -1 + math.sin(a) * 0.55), 0.8, C.cream)
		end
		ball(model, Vector3.new(-1.8, 9.0, -1), 0.9, C.yellow)
	end)
end

builders.Donut = function()
	return buildStall("Donut", C.pink, C.purple, "🍩", function(model)
		-- Donut als Ring aus Kugeln
		for i = 0, 9 do
			local a = i / 10 * math.pi * 2
			ball(model, Vector3.new(-1.8 + math.cos(a) * 1.0, 8.0 + math.sin(a) * 1.0, -1), 0.9, (i % 2 == 0) and C.pink or C.wood)
		end
	end)
end

builders.BalloonStall = function()
	return buildStall("BalloonStall", C.teal, C.pink, "🎈", function(model)
		-- Ballon-Traube auf dem Dach
		local colors = { C.red, C.yellow, C.blue, C.lime, C.pink, C.purple, C.orange }
		for i = 1, 7 do
			local a = i / 7 * math.pi * 2
			local pos = Vector3.new(-1.6 + math.cos(a) * 1.1, 9.6 + (i % 3) * 0.6, -1 + math.sin(a) * 0.8)
			ball(model, pos, 1.4, colors[i], { Name = "RoofBalloon" })
			beam(model, Vector3.new(-1.6, 6.6, -1), pos - Vector3.new(0, 0.7, 0), 0.06, C.white)
		end
		-- Ballons an der Theke
		for i, x in ipairs({ -2.2, 2.2 }) do
			ball(model, Vector3.new(x, 5.4, 2.2), 1.1, colors[i + 2])
			beam(model, Vector3.new(x, 3.3, 1.9), Vector3.new(x, 4.85, 2.2), 0.05, C.white)
		end
	end)
end

builders.Milkshake = function()
	return buildStall("Milkshake", C.teal, C.pink, "🥤", function(model)
		cylinder(model, CFrame.new(-1.8, 7.7, -1), 1.4, 2, C.pink, { Transparency = 0.1 })
		ball(model, Vector3.new(-1.8, 8.8, -1), 1.5, C.white)
		ball(model, Vector3.new(-1.8, 9.5, -1), 0.5, C.red)
		part(model, { Size = Vector3.new(0.2, 1.6, 0.2), CFrame = CFrame.new(-1.5, 9.4, -1) * CFrame.Angles(0, 0, math.rad(-15)), Color = C.yellow })
	end)
end

---------------------------------------------------------------------------
-- Service: Toilettenhäuschen, Aussichtsturm
---------------------------------------------------------------------------
builders.Toilet = function()
	local model = newModel("Toilet")
	local wall = Color3.fromRGB(150, 210, 235)
	part(model, { Size = Vector3.new(7, 0.4, 6), CFrame = CFrame.new(0, 0.2, -0.4), Color = C.white })
	part(model, { Size = Vector3.new(6.2, 4.6, 5), CFrame = CFrame.new(0, 2.7, -0.6), Color = wall })
	-- Ecksäulen in Weiß
	for _, x in ipairs({ -3.05, 3.05 }) do
		for _, z in ipairs({ -3.05, 1.85 }) do
			part(model, { Size = Vector3.new(0.4, 4.8, 0.4), CFrame = CFrame.new(x, 2.8, z), Color = C.white })
		end
	end
	-- Satteldach
	for _, side in ipairs({ -1, 1 }) do
		local roof = part(model, { Class = "WedgePart", Size = Vector3.new(5.8, 2.2, 3.7), Color = C.red })
		-- WedgePart: hohe Seite liegt bei +Z, also vordere Hälfte umdrehen, damit der First in der Mitte ist
		roof.CFrame = CFrame.new(0, 6.1, -0.6 + side * 1.75) * CFrame.Angles(0, side == 1 and math.pi or 0, 0)
	end
	part(model, { Size = Vector3.new(7, 0.3, 0.6), CFrame = CFrame.new(0, 7.2, -0.6), Color = C.white })
	-- Zwei Türen mit Herz
	for i, x in ipairs({ -1.5, 1.5 }) do
		part(model, { Name = (i == 1) and "Door" or "Door2", Size = Vector3.new(1.8, 3.4, 0.2), CFrame = CFrame.new(x, 2.1, 1.95), Color = C.wood, Material = Enum.Material.WoodPlanks })
		part(model, { Size = Vector3.new(0.6, 0.6, 0.1), CFrame = CFrame.new(x, 3.2, 2.08) * CFrame.Angles(0, 0, math.pi / 4), Color = C.pink, CanCollide = false })
		ball(model, Vector3.new(x + 0.6, 2, 2.1), 0.25, C.yellow)
	end
	-- Schild
	local sign = part(model, { Name = "Sign", Size = Vector3.new(3.6, 1, 0.2), CFrame = CFrame.new(0, 4.5, 2), Color = C.white })
	nameGui(sign)
	iconBillboard(sign, "🚻", 2.6)
	-- Blumenkästen an den Seiten
	for _, x in ipairs({ -3.3, 3.3 }) do
		part(model, { Size = Vector3.new(0.6, 0.5, 2.4), CFrame = CFrame.new(x, 2.2, -0.6), Color = C.wood })
		for k = -1, 1 do
			ball(model, Vector3.new(x, 2.6, -0.6 + k * 0.7), 0.5, ({ C.pink, C.yellow, C.purple })[k + 2])
		end
		part(model, { Size = Vector3.new(0.15, 1.4, 1.8), CFrame = CFrame.new(x, 3.4, -0.6), Color = Color3.fromRGB(200, 235, 255), Material = Enum.Material.Glass, Transparency = 0.3 })
	end
	-- Busch
	ball(model, Vector3.new(-3.4, 1, 2.4), 1.6, C.green)
	ball(model, Vector3.new(3.4, 1, 2.4), 1.4, C.darkGreen)
	return model
end

builders.ViewTower = function()
	local model = newModel("ViewTower")
	local top = 26
	part(model, { Size = Vector3.new(11.5, 0.6, 11.5), CFrame = CFrame.new(0, 0.3, 0), Color = C.cream })
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			beam(model, Vector3.new(x * 5, 0.5, z * 5), Vector3.new(x * 3.2, top, z * 3.2), 0.9, C.white)
		end
	end
	-- Querstreben
	for h = 7, 21, 7 do
		local r = 5 - (h / top) * 1.8
		for i = 0, 3 do
			local a1 = i * math.pi / 2 + math.pi / 4
			local a2 = a1 + math.pi / 2
			local p1 = Vector3.new(math.cos(a1), 0, math.sin(a1)) * r * math.sqrt(2) + Vector3.new(0, h, 0)
			local p2 = Vector3.new(math.cos(a2), 0, math.sin(a2)) * r * math.sqrt(2) + Vector3.new(0, h, 0)
			beam(model, p1, p2, 0.45, C.blue)
		end
	end
	-- Aufzugsschacht
	cylinder(model, CFrame.new(0, top / 2, 0), 2.6, top, Color3.fromRGB(190, 230, 255), { Material = Enum.Material.Glass, Transparency = 0.4 })
	-- Aussichtsplattform
	part(model, { Name = "Platform", Size = Vector3.new(10, 0.6, 10), CFrame = CFrame.new(0, top + 0.3, 0), Color = C.wood, Material = Enum.Material.WoodPlanks })
	for i = 0, 3 do
		local rail = part(model, { Size = Vector3.new(10, 1.3, 0.3), Color = C.white })
		rail.CFrame = CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, top + 1.25, 4.85)
	end
	-- Dach
	for k, d in ipairs({ 11, 8, 5, 2.4 }) do
		cylinder(model, CFrame.new(0, top + 6 + k * 0.9, 0), d, 0.9, (k % 2 == 1) and C.red or C.white)
	end
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			part(model, { Size = Vector3.new(0.4, 6.5, 0.4), CFrame = CFrame.new(x * 4.6, top + 3.6, z * 4.6), Color = C.white })
		end
	end
	cylinder(model, CFrame.new(0, top + 11.5, 0), 0.25, 4, C.grey)
	part(model, { Size = Vector3.new(2.2, 1.3, 0.1), CFrame = CFrame.new(1.1, top + 12.8, 0), Color = C.yellow, CanCollide = false })
	-- Aufzug unten und oben
	part(model, { Name = "ElevatorDoor", Size = Vector3.new(2.4, 3.6, 0.3), CFrame = CFrame.new(0, 2.1, 5.6), Color = C.purple })
	part(model, { Name = "TopPanel", Size = Vector3.new(1.4, 1.6, 0.3), CFrame = CFrame.new(0, top + 1.4, 1.5), Color = C.purple })
	part(model, { Name = "TowerTop", Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(0, top + 3.5, 3), Transparency = 1, CanCollide = false, CanQuery = false })
	local sign = part(model, { Name = "Sign", Size = Vector3.new(5, 1.2, 0.2), CFrame = CFrame.new(0, 4.6, 5.7), Color = C.blue })
	nameGui(sign)
	iconBillboard(sign, "🗼", 2.4)
	return model
end

---------------------------------------------------------------------------
-- Wasser & Brücken
-- Jedes Wasserfeld ist eine runde Scheibe, die etwas über das Feld hinausragt.
-- Nebeneinander gemalt ergeben sie runde Teiche und geschwungene Bäche.
---------------------------------------------------------------------------
local WATER = Color3.fromRGB(70, 175, 235)
local WATER_DEEP = Color3.fromRGB(40, 130, 205)
local SAND = Color3.fromRGB(232, 214, 165)

local function lily(model, x, z)
	local pad = cylinder(model, CFrame.new(x, 0.26, z), 1.2, 0.05, C.green)
	pad.CanCollide = false
	if math.random() < 0.5 then
		ball(model, Vector3.new(x + 0.2, 0.4, z), 0.45, C.pink, { CanCollide = false })
	end
end

local function reeds(model, x, z)
	for i = 1, 4 do
		local h = 1.6 + math.random() * 1.2
		local reed = cylinder(model, CFrame.new(x + (math.random() - 0.5) * 1.2, h / 2, z + (math.random() - 0.5) * 1.2), 0.15, h, C.darkGreen)
		reed.CanCollide = false
		if i % 2 == 0 then
			cylinder(model, CFrame.new(reed.Position.X, h + 0.2, reed.Position.Z), 0.3, 0.6, C.brown, { CanCollide = false })
		end
	end
end

local function waterBody(model, diameter)
	cylinder(model, CFrame.new(0, 0.06, 0), diameter + 1.2, 0.12, SAND, { Name = "Shore", CanCollide = false })
	cylinder(model, CFrame.new(0, 0.17, 0), diameter, 0.12, WATER, { Name = "Water", Material = Enum.Material.Glass, Transparency = 0.1, CanCollide = false })
	cylinder(model, CFrame.new(0, 0.2, 0), diameter * 0.6, 0.08, WATER_DEEP, { Name = "Deep", CanCollide = false })
end

builders.Water = function()
	local model = newModel("Water")
	waterBody(model, 5.9)
	if math.random() < 0.3 then
		lily(model, (math.random() - 0.5) * 2.4, (math.random() - 0.5) * 2.4)
	end
	return model
end

builders.PondSmall = function()
	local model = newModel("PondSmall")
	waterBody(model, 11.4)
	lily(model, 2.2, -1.5)
	lily(model, -2.6, 1.8)
	lily(model, 0.8, 2.9)
	reeds(model, -4.4, -3.4)
	for i = 0, 2 do
		local a = 2.2 + i * 0.35
		local rockPart = part(model, { Size = Vector3.new(1.4, 0.9, 1.1), Color = C.grey })
		rockPart.CFrame = CFrame.new(math.cos(a) * 6, 0.4, math.sin(a) * 6) * CFrame.Angles(0.2, a, 0.1)
	end
	return model
end

builders.PondLarge = function()
	local model = newModel("PondLarge")
	waterBody(model, 19.2)
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2 + 0.3
		local r = 4 + (i % 3) * 2
		lily(model, math.cos(a) * r, math.sin(a) * r)
	end
	reeds(model, -7.5, -5)
	reeds(model, 7, 6)
	reeds(model, 8, -4)
	for i = 0, 4 do
		local a = 3.6 + i * 0.3
		local rockPart = part(model, { Size = Vector3.new(1.8, 1.1, 1.4), Color = (i % 2 == 0) and C.grey or Color3.fromRGB(130, 130, 140) })
		rockPart.CFrame = CFrame.new(math.cos(a) * 10, 0.5, math.sin(a) * 10) * CFrame.Angles(0.15, a, 0.1)
	end
	-- kleine Insel mit Busch
	cylinder(model, CFrame.new(-3, 0.3, 3), 3.2, 0.3, SAND)
	ball(model, Vector3.new(-3, 1, 3), 1.8, C.green)
	return model
end

builders.BridgeWood = function()
	local model = newModel("BridgeWood")
	for i = 0, 3 do
		part(model, { Size = Vector3.new(4, 0.3, 0.95), CFrame = CFrame.new(0, 0.55, -1.5 + i), Color = (i % 2 == 0) and C.wood or Color3.fromRGB(165, 115, 70), Material = Enum.Material.WoodPlanks })
	end
	part(model, { Size = Vector3.new(4, 0.4, 4), CFrame = CFrame.new(0, 0.25, 0), Color = C.brown, Transparency = 0 })
	-- Geländer links/rechts als eigene Gruppen (fallen weg, wenn Brücken nebeneinander liegen)
	for _, side in ipairs({ { "RailXn", -1.85 }, { "RailXp", 1.85 } }) do
		local rail = edgeGroup(model, side[1])
		local x = side[2]
		for _, z in ipairs({ -1.7, 1.7 }) do
			part(rail, { Size = Vector3.new(0.3, 1.5, 0.3), CFrame = CFrame.new(x, 1.3, z), Color = C.brown })
		end
		part(rail, { Size = Vector3.new(0.25, 0.25, 4), CFrame = CFrame.new(x, 1.95, 0), Color = C.wood })
	end
	return model
end

builders.BridgeStone = function()
	local model = newModel("BridgeStone")
	local stone = Color3.fromRGB(190, 185, 175)
	local h = 1.6
	local rampLen = math.sqrt(4 * 4 + (h - 0.3) ^ 2)
	local angle = math.atan((h - 0.3) / 4)
	-- Rampen und Scheitel
	local r1 = part(model, { Size = Vector3.new(4, 0.4, rampLen), Color = stone, Material = Enum.Material.Cobblestone })
	r1.CFrame = CFrame.new(0, (0.3 + h) / 2, -4) * CFrame.Angles(angle, 0, 0)
	local r2 = part(model, { Size = Vector3.new(4, 0.4, rampLen), Color = stone, Material = Enum.Material.Cobblestone })
	r2.CFrame = CFrame.new(0, (0.3 + h) / 2, 4) * CFrame.Angles(-angle, 0, 0)
	part(model, { Size = Vector3.new(4, 0.4, 4.2), CFrame = CFrame.new(0, h, 0), Color = stone, Material = Enum.Material.Cobblestone })
	-- Brüstungen (eigene Gruppen, fallen weg, wenn Brücken nebeneinander liegen)
	for _, side in ipairs({ { "RailXn", -1.8 }, { "RailXp", 1.8 } }) do
		local rail = edgeGroup(model, side[1])
		local x = side[2]
		local w1 = part(rail, { Size = Vector3.new(0.4, 0.8, rampLen), Color = C.white })
		w1.CFrame = r1.CFrame * CFrame.new(x, 0.6, 0)
		local w2 = part(rail, { Size = Vector3.new(0.4, 0.8, rampLen), Color = C.white })
		w2.CFrame = r2.CFrame * CFrame.new(x, 0.6, 0)
		part(rail, { Size = Vector3.new(0.4, 0.8, 4.2), CFrame = CFrame.new(x, h + 0.6, 0), Color = C.white })
		ball(rail, Vector3.new(x, h + 1.2, 0), 0.6, C.yellow)
	end
	-- Bogen darunter
	local arch = part(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.6, 3, 3), Color = Color3.fromRGB(150, 145, 135) })
	arch.CFrame = CFrame.new(0, -0.2, 0) * CFrame.Angles(0, 0, 0)
	arch.CanCollide = false
	return model
end

---------------------------------------------------------------------------
-- Eingangsportal
---------------------------------------------------------------------------
builders.Entrance = function()
	local model = newModel("Entrance")
	for _, x in ipairs({ -6, 6 }) do
		cylinder(model, CFrame.new(x, 4, 0), 2.6, 8, C.purple)
		ball(model, Vector3.new(x, 8.6, 0), 2.4, C.yellow)
		ball(model, Vector3.new(x, 10, 0), 0.9, C.red)
	end
	local arch = part(model, { Name = "Arch", Size = Vector3.new(12, 2.4, 1.2), CFrame = CFrame.new(0, 7.6, 0), Color = C.pink })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "OwnerSign"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.Text = "PARK"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = C.white
	label.TextStrokeTransparency = 0.4
	label.Parent = gui
	gui.Parent = arch
	local back = gui:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = arch
	-- Kassenhäuschen
	part(model, { Size = Vector3.new(2.4, 3, 2.4), CFrame = CFrame.new(-4.2, 1.5, -2), Color = C.teal })
	part(model, { Size = Vector3.new(2.8, 0.4, 2.8), CFrame = CFrame.new(-4.2, 3.2, -2), Color = C.white })
	return model
end

---------------------------------------------------------------------------
-- Fahrgeschäfte
---------------------------------------------------------------------------

-- Kinderkarussell (4 x 4): Rotor dreht sich, Pferde wippen
builders.Carousel = function()
	local model = newModel("Carousel")
	cylinder(model, CFrame.new(0, 0.3, 0), 15, 0.6, C.cream)
	local rotor = subModel(model, "Rotor", CFrame.new(0, 0.6, 0))
	cylinder(rotor, CFrame.new(0, 0.9, 0), 13, 0.6, C.blue)
	cylinder(rotor, CFrame.new(0, 5, 0), 1.6, 8.4, C.yellow)
	cylinder(rotor, CFrame.new(0, 9.4, 0), 14, 0.7, C.red)
	cylinder(rotor, CFrame.new(0, 10.2, 0), 9, 1, C.white)
	cylinder(rotor, CFrame.new(0, 11, 0), 4.5, 1, C.red)
	ball(rotor, Vector3.new(0, 12, 0), 1.4, C.yellow)
	local horses = 8
	for i = 1, horses do
		local a = (i - 1) / horses * math.pi * 2
		local pos = Vector3.new(math.cos(a) * 5, 0, math.sin(a) * 5)
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		cylinder(rotor, CFrame.new(pos.X, 5.2, pos.Z), 0.3, 8, C.yellow, { Material = Enum.Material.Metal })
		local horseCF = CFrame.lookAt(pos + Vector3.new(0, 3, 0), pos + Vector3.new(0, 3, 0) + tangent)
		local horse = subModel(model, "Horse" .. i, horseCF)
		horse:SetAttribute("Angle", a)
		local color = RAINBOW[((i - 1) % #RAINBOW) + 1]
		part(horse, { Size = Vector3.new(1, 1.2, 2.6), CFrame = horseCF, Color = C.white })
		part(horse, { Size = Vector3.new(0.8, 1.4, 0.9), CFrame = horseCF * CFrame.new(0, 0.9, -1.4), Color = C.white })
		part(horse, { Size = Vector3.new(0.3, 0.7, 1.2), CFrame = horseCF * CFrame.new(0, 1.3, -0.8), Color = color })
		seat(horse, horseCF * CFrame.new(0, 0.8, 0.2), color)
	end
	entrancePost(model, 6.6, 7.2, "🎠", C.pink)
	return model
end

-- Teetassenfahrt (5 x 5): Plattform dreht sich, Tassen drehen sich zusätzlich
builders.Teacups = function()
	local model = newModel("Teacups")
	cylinder(model, CFrame.new(0, 0.3, 0), 19.5, 0.6, C.cream)
	local platform = subModel(model, "Platform", CFrame.new(0, 0.6, 0))
	cylinder(platform, CFrame.new(0, 0.85, 0), 17.5, 0.5, C.teal)
	cylinder(platform, CFrame.new(0, 2, 0), 3, 2.4, C.pink)
	ball(platform, Vector3.new(0, 3.6, 0), 2.4, C.yellow)
	local cupColors = { C.pink, C.blue, C.yellow, C.purple }
	for i = 1, 4 do
		local a = (i - 1) / 4 * math.pi * 2
		local center = Vector3.new(math.cos(a) * 5.4, 1.1, math.sin(a) * 5.4)
		local cup = subModel(model, "Cup" .. i, CFrame.new(center))
		cup:SetAttribute("Angle", a)
		cylinder(cup, CFrame.new(center + Vector3.new(0, 0.3, 0)), 4.8, 0.6, C.white)
		cylinder(cup, CFrame.new(center + Vector3.new(0, 1.4, 0)), 5, 1.8, cupColors[i])
		cylinder(cup, CFrame.new(center + Vector3.new(0, 1.6, 0)), 1, 1.6, C.white)
		part(cup, { Size = Vector3.new(0.4, 1.4, 1.2), CFrame = CFrame.new(center + Vector3.new(2.6, 1.6, 0)), Color = cupColors[i] })
		for s = 1, 3 do
			local sa = (s - 1) / 3 * math.pi * 2
			local sp = center + Vector3.new(math.cos(sa) * 1.5, 1.4, math.sin(sa) * 1.5)
			seat(cup, CFrame.lookAt(sp, Vector3.new(center.X, sp.Y, center.Z)), C.white)
		end
	end
	entrancePost(model, 8.6, 9.2, "☕", C.teal)
	return model
end

-- Riesenrad (6 x 4): Rad dreht sich um die Nabe, Gondeln bleiben aufrecht
local FERRIS_HUB = Vector3.new(0, 14, 0)
local FERRIS_RADIUS = 10
local FERRIS_GONDOLAS = 8
ModelFactory.FerrisHub = FERRIS_HUB
ModelFactory.FerrisRadius = FERRIS_RADIUS

-- Riesenrutsche: Turm mit Plattform, 5 bunte Wellenbahnen, Rutschmatten mit Sitz
builders.GiantSlide = function()
	local model = newModel("GiantSlide")
	local top = SlideTrack.TOP_Y
	local zTop = SlideTrack.Z_TOP
	local halfW = SlideTrack.LANES * SlideTrack.LANE_WIDTH / 2
	local laneColors = { C.red, C.orange, C.yellow, C.teal, C.purple }
	-- Startplattform und Turm
	part(model, { Name = "Platform", Size = Vector3.new(halfW * 2 + 1, 1, 6), CFrame = CFrame.new(0, top - 0.5, zTop - 3.5), Color = C.wood, Material = Enum.Material.WoodPlanks })
	for _, x in ipairs({ -halfW, halfW }) do
		for _, z in ipairs({ zTop - 6, zTop - 1 }) do
			part(model, { Size = Vector3.new(0.9, top, 0.9), CFrame = CFrame.new(x, top / 2, z), Color = C.white })
		end
	end
	for h = 5, top - 3, 5 do
		part(model, { Size = Vector3.new(halfW * 2, 0.4, 0.4), CFrame = CFrame.new(0, h, zTop - 6), Color = C.blue })
		beam(model, Vector3.new(-halfW, h, zTop - 6), Vector3.new(halfW, h + 4, zTop - 6), 0.35, C.blue)
	end
	-- Geländer hinten und an den Seiten
	part(model, { Size = Vector3.new(halfW * 2 + 1, 1.2, 0.3), CFrame = CFrame.new(0, top + 0.6, zTop - 6.4), Color = C.white })
	for _, x in ipairs({ -halfW - 0.4, halfW + 0.4 }) do
		part(model, { Size = Vector3.new(0.3, 1.2, 6), CFrame = CFrame.new(x, top + 0.6, zTop - 3.5), Color = C.white })
	end
	-- Bunte Zeltdach-Streifen über dem Start
	for i = 1, SlideTrack.LANES do
		local x = SlideTrack.LaneX(i)
		local roof = part(model, { Size = Vector3.new(SlideTrack.LANE_WIDTH, 0.3, 6.5), Color = laneColors[i] })
		roof.CFrame = CFrame.new(x, top + 5.5, zTop - 3.2) * CFrame.Angles(math.rad(12), 0, 0)
	end
	for _, x in ipairs({ -halfW, halfW }) do
		part(model, { Size = Vector3.new(0.4, 5.5, 0.4), CFrame = CFrame.new(x, top + 2.75, zTop - 0.6), Color = C.white })
	end
	-- Leiter (Deko)
	for h = 1, top - 1, 1.5 do
		part(model, { Size = Vector3.new(2.4, 0.25, 0.4), CFrame = CFrame.new(halfW - 2, h, zTop - 7), Color = C.wood })
	end
	-- Bahnen aus kurzen Segmenten
	local steps = 28
	for lane = 1, SlideTrack.LANES do
		for k = 0, steps - 1 do
			local a = SlideTrack.Point(lane, k / steps)
			local b = SlideTrack.Point(lane, (k + 1) / steps)
			local len = (b - a).Magnitude + 0.3
			local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.45, 0)
			part(model, { Size = Vector3.new(SlideTrack.LANE_WIDTH - 0.5, 0.3, len), CFrame = cf, Color = laneColors[lane], Material = Enum.Material.SmoothPlastic })
			for _, side in ipairs({ -1, 1 }) do
				part(model, { Size = Vector3.new(0.25, 0.9, len), CFrame = cf * CFrame.new(side * (SlideTrack.LANE_WIDTH / 2 - 0.2), 0.45, 0), Color = C.white })
			end
			if k % 5 == 2 and a.Y > 3 then
				part(model, { Size = Vector3.new(0.5, a.Y - 0.6, 0.5), CFrame = CFrame.new(a.X, (a.Y - 0.6) / 2, a.Z), Color = C.grey })
			end
		end
		-- Rutschmatte mit Sitz (fährt die Bahn hinunter)
		local start = SlideTrack.CFrameAt(lane, 0)
		local mat = subModel(model, "Mat" .. lane, start)
		part(mat, { Name = "Sack", Size = Vector3.new(2.4, 0.3, 3.4), CFrame = start * CFrame.new(0, -0.1, 0), Color = C.cream, CanCollide = false })
		seat(mat, start * CFrame.new(0, 0.25, 0.3), laneColors[lane])
	end
	-- Weiches Landekissen unten
	part(model, { Size = Vector3.new(halfW * 2, 0.8, 4), CFrame = CFrame.new(0, 0.5, SlideTrack.Z_BOTTOM + 2.5), Color = C.blue, Material = Enum.Material.Fabric })
	-- Schild und Einstieg
	local sign = part(model, { Name = "Sign", Size = Vector3.new(10, 2, 0.3), CFrame = CFrame.new(0, top + 7.5, zTop - 3), Color = C.pink })
	nameGui(sign)
	iconBillboard(sign, "🛝", 3)
	entrancePost(model, halfW - 1.5, SlideTrack.Z_BOTTOM + 4.5, "🛝", C.pink)
	return model
end

-- Wasserrutsche: Turm, zwei geschlängelte Bahnen, Becken vorne
builders.WaterSlide = function()
	local model = newModel("WaterSlide")
	local cfg = SlideTrack.Config("WaterSlide")
	local top = cfg.topY
	local zTop = cfg.zTop
	local colors = { C.teal, C.yellow }
	-- Turm hinten
	part(model, { Name = "Platform", Size = Vector3.new(14, 1, 5), CFrame = CFrame.new(0, top - 0.5, zTop - 2.5), Color = C.white })
	for _, x in ipairs({ -6.5, 6.5 }) do
		for _, z in ipairs({ zTop - 4.6, zTop - 0.4 }) do
			part(model, { Size = Vector3.new(0.8, top, 0.8), CFrame = CFrame.new(x, top / 2, z), Color = C.blue })
		end
	end
	part(model, { Size = Vector3.new(14, 1.1, 0.3), CFrame = CFrame.new(0, top + 0.55, zTop - 4.9), Color = C.white })
	for _, x in ipairs({ -7, 7 }) do
		part(model, { Size = Vector3.new(0.3, 1.1, 5), CFrame = CFrame.new(x, top + 0.55, zTop - 2.5), Color = C.white })
	end
	-- Sonnendach
	for i = 0, 3 do
		part(model, { Size = Vector3.new(3.5, 0.3, 5.4), CFrame = CFrame.new(-5.25 + i * 3.5, top + 4.5, zTop - 2.5), Color = (i % 2 == 0) and C.teal or C.white })
	end
	for _, x in ipairs({ -6.8, 6.8 }) do
		part(model, { Size = Vector3.new(0.3, 4.3, 0.3), CFrame = CFrame.new(x, top + 2.3, zTop - 0.4), Color = C.white })
	end
	-- Bahnen (Halbröhren)
	local steps = 30
	for lane = 1, cfg.lanes do
		for k = 0, steps - 1 do
			local a = SlideTrack.Point(lane, k / steps, "WaterSlide")
			local b = SlideTrack.Point(lane, (k + 1) / steps, "WaterSlide")
			local len = (b - a).Magnitude + 0.3
			local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.5, 0)
			part(model, { Size = Vector3.new(3.2, 0.3, len), CFrame = cf, Color = colors[lane] })
			part(model, { Size = Vector3.new(2.6, 0.08, len), CFrame = cf * CFrame.new(0, 0.2, 0), Color = Color3.fromRGB(120, 200, 255), Material = Enum.Material.Glass, Transparency = 0.35 })
			for _, side in ipairs({ -1, 1 }) do
				part(model, { Size = Vector3.new(0.3, 1.4, len), CFrame = cf * CFrame.new(side * 1.6, 0.6, 0) * CFrame.Angles(0, 0, side * math.rad(-18)), Color = colors[lane] })
			end
			if k % 6 == 3 and a.Y > 3 then
				part(model, { Size = Vector3.new(0.5, a.Y - 0.8, 0.5), CFrame = CFrame.new(a.X, (a.Y - 0.8) / 2, a.Z), Color = C.white })
			end
		end
		-- Schwimmreifen mit Sitz
		local start = SlideTrack.CFrameAt(lane, 0, "WaterSlide")
		local mat = subModel(model, "Mat" .. lane, start)
		cylinder(mat, start * CFrame.new(0, -0.1, 0), 2.8, 0.6, (lane == 1) and C.red or C.orange, { CanCollide = false })
		seat(mat, start * CFrame.new(0, 0.3, 0), C.white)
	end
	-- Becken vorne
	local pz = cfg.poolZ
	part(model, { Size = Vector3.new(12.6, 0.4, 9), CFrame = CFrame.new(0, 0.2, pz), Color = C.white })
	part(model, { Name = "PoolWater", Size = Vector3.new(11.6, 0.9, 8), CFrame = CFrame.new(0, 0.75, pz), Color = Color3.fromRGB(70, 170, 240), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false })
	for _, side in ipairs({ -1, 1 }) do
		part(model, { Size = Vector3.new(0.6, 1.6, 9), CFrame = CFrame.new(side * 6.1, 0.8, pz), Color = C.white })
	end
	part(model, { Size = Vector3.new(12.6, 1.6, 0.6), CFrame = CFrame.new(0, 0.8, pz + 4.3), Color = C.white })
	local splashPart = part(model, { Name = "SplashPoint", Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(0, 1.4, pz - 2), Transparency = 1, CanCollide = false, CanQuery = false })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Splash"
	emitter.Color = ColorSequence.new(Color3.fromRGB(200, 235, 255))
	emitter.Size = NumberSequence.new(0.8, 0.2)
	emitter.Transparency = NumberSequence.new(0.1, 1)
	emitter.Lifetime = NumberRange.new(0.6, 1)
	emitter.Speed = NumberRange.new(10, 16)
	emitter.SpreadAngle = Vector2.new(50, 50)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Rate = 0
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = splashPart
	local sign = part(model, { Name = "Sign", Size = Vector3.new(8, 1.6, 0.3), CFrame = CFrame.new(0, top + 6, zTop - 2.5), Color = C.blue })
	nameGui(sign)
	iconBillboard(sign, "🌊", 2.6)
	entrancePost(model, 6.8, 19.2, "🌊", C.teal)
	return model
end

-- Wildwasserbahn: Kanal (FlumeTrack), Station, Lifthügel mit Felsen, Boote
builders.LogFlume = function()
	local model = newModel("LogFlume")
	local samples = FlumeTrack.Samples()
	local n = #samples
	for i = 1, n, 2 do
		local a = samples[i].pos
		local b = samples[(i + 1) % n + 1].pos
		local len = (b - a).Magnitude + 0.4
		local cf = CFrame.lookAt((a + b) / 2, b)
		part(model, { Size = Vector3.new(5, 0.4, len), CFrame = cf * CFrame.new(0, -0.9, 0), Color = C.wood, Material = Enum.Material.WoodPlanks })
		part(model, { Size = Vector3.new(4.2, 0.3, len), CFrame = cf * CFrame.new(0, -0.45, 0), Color = Color3.fromRGB(60, 160, 230), Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false })
		for _, side in ipairs({ -1, 1 }) do
			part(model, { Size = Vector3.new(0.4, 1.6, len), CFrame = cf * CFrame.new(side * 2.5, -0.2, 0), Color = C.brown, Material = Enum.Material.WoodPlanks })
		end
		if i % 6 == 1 and a.Y > 2.5 then
			part(model, { Size = Vector3.new(0.7, a.Y - 1.1, 0.7), CFrame = CFrame.new(a.X, (a.Y - 1.1) / 2, a.Z), Color = C.brown })
		end
	end
	-- Felsenberg unter dem Lift
	for _, r in ipairs({ { -6, -16, 9 }, { 2, -17, 11 }, { 10, -15, 9 }, { -12, -10, 6 }, { 15, -8, 8 } }) do
		ball(model, Vector3.new(r[1], r[3] / 2 - 1, r[2]), r[3], C.rock, { Material = Enum.Material.Slate })
	end
	ball(model, Vector3.new(0, 7, -21), 6, C.green)
	ball(model, Vector3.new(-17, 3, -18), 5, C.darkGreen)
	-- Station mit Holzsteg
	part(model, { Name = "Station", Size = Vector3.new(4, 1, 12), CFrame = CFrame.new(-8, 0.9, 16), Color = C.wood, Material = Enum.Material.WoodPlanks })
	part(model, { Size = Vector3.new(6, 0.4, 13), CFrame = CFrame.new(-10, 6, 16), Color = C.red })
	for _, z in ipairs({ 10.5, 21.5 }) do
		part(model, { Size = Vector3.new(0.4, 5, 0.4), CFrame = CFrame.new(-7.5, 3.5, z), Color = C.white })
	end
	-- Platsch-Punkt
	local sp = FlumeTrack.CONTROL[FlumeTrack.SPLASH_INDEX]
	local splashPart = part(model, { Name = "SplashPoint", Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(sp + Vector3.new(0, 1, 0)), Transparency = 1, CanCollide = false, CanQuery = false })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Splash"
	emitter.Color = ColorSequence.new(Color3.fromRGB(200, 235, 255))
	emitter.Size = NumberSequence.new(1.2, 0.3)
	emitter.Transparency = NumberSequence.new(0.1, 1)
	emitter.Lifetime = NumberRange.new(0.7, 1.2)
	emitter.Speed = NumberRange.new(14, 22)
	emitter.SpreadAngle = Vector2.new(60, 60)
	emitter.Acceleration = Vector3.new(0, -35, 0)
	emitter.Rate = 0
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = splashPart
	-- Boote (Baumstämme mit 2 Sitzen)
	for k = 1, FlumeTrack.BOATS do
		local cf = FlumeTrack.CFrameAt(-(k - 1) * FlumeTrack.BOAT_SPACING)
		local boat = subModel(model, "Boat" .. k, cf)
		cylinder(boat, cf * CFrame.new(0, 0, 0) * CFrame.Angles(math.pi / 2, 0, 0), 3.2, 6, C.brown, { CanCollide = false })
		part(boat, { Size = Vector3.new(2.6, 0.5, 4.6), CFrame = cf * CFrame.new(0, 0.9, 0), Color = C.wood, CanCollide = false })
		seat(boat, cf * CFrame.new(0, 1.3, -1), C.red)
		seat(boat, cf * CFrame.new(0, 1.3, 1.2), C.red)
	end
	local sign = part(model, { Name = "Sign", Size = Vector3.new(10, 2, 0.3), CFrame = CFrame.new(0, 17, -19), Color = C.brown })
	nameGui(sign)
	iconBillboard(sign, "🛶", 3)
	entrancePost(model, -5.5, 22.5, "🛶", C.brown)
	return model
end

-- Restaurant: begehbar, Theke hinten, 4 Tische mit je 2 Stühlen
builders.Restaurant = function()
	local model = newModel("Restaurant")
	local h = 7
	part(model, { Name = "Floor", Size = Vector3.new(19.6, 0.4, 19.6), CFrame = CFrame.new(0, 0.2, 0), Color = C.wood, Material = Enum.Material.WoodPlanks })
	local wall = Color3.fromRGB(255, 225, 190)
	part(model, { Size = Vector3.new(19.6, h, 0.5), CFrame = CFrame.new(0, h / 2 + 0.4, -9.55), Color = wall })
	for _, x in ipairs({ -9.55, 9.55 }) do
		part(model, { Size = Vector3.new(0.5, h, 19.6), CFrame = CFrame.new(x, h / 2 + 0.4, 0), Color = wall })
		-- Fenster
		for _, z in ipairs({ -3, 4 }) do
			part(model, { Size = Vector3.new(0.6, 2.4, 3.2), CFrame = CFrame.new(x, 4, z), Color = Color3.fromRGB(200, 235, 255), Material = Enum.Material.Glass, Transparency = 0.3 })
		end
	end
	-- Vorderwand mit Tür in der Mitte
	for _, x in ipairs({ -6, 6 }) do
		part(model, { Size = Vector3.new(7.6, h, 0.5), CFrame = CFrame.new(x, h / 2 + 0.4, 9.55), Color = wall })
		part(model, { Size = Vector3.new(4, 2.6, 0.6), CFrame = CFrame.new(x, 4, 9.6), Color = Color3.fromRGB(200, 235, 255), Material = Enum.Material.Glass, Transparency = 0.3 })
	end
	part(model, { Size = Vector3.new(4.4, 2, 0.5), CFrame = CFrame.new(0, h - 0.6, 9.55), Color = wall })
	-- Dach mit Streifen-Markise vorne
	part(model, { Size = Vector3.new(20.4, 0.6, 20.4), CFrame = CFrame.new(0, h + 0.7, 0), Color = C.red })
	for i = 0, 7 do
		local awning = part(model, { Size = Vector3.new(2.5, 0.25, 3), Color = (i % 2 == 0) and C.red or C.white })
		awning.CFrame = CFrame.new(-8.75 + i * 2.5, h - 0.2, 11) * CFrame.Angles(math.rad(-18), 0, 0)
	end
	-- Theke und Küche hinten (dort steht der Koch)
	part(model, { Name = "StallFloor", Size = Vector3.new(12, 0.2, 3), CFrame = CFrame.new(0, 0.5, -7.6), Color = C.white })
	part(model, { Name = "Counter", Size = Vector3.new(12, 0.4, 1.4), CFrame = CFrame.new(0, 3.2, -5.6), Color = C.white })
	part(model, { Size = Vector3.new(12, 2.8, 1), CFrame = CFrame.new(0, 1.8, -5.6), Color = C.brown })
	part(model, { Size = Vector3.new(10, 0.3, 0.8), CFrame = CFrame.new(0, 5, -9.1), Color = C.wood })
	for i = 0, 3 do
		ball(model, Vector3.new(-3.6 + i * 2.4, 5.5, -9.1), 0.8, RAINBOW[i + 1])
	end
	-- Tische und Stühle
	for _, t in ipairs({ { -5, -1 }, { 5, -1 }, { -5, 5 }, { 5, 5 } }) do
		local tx, tz = t[1], t[2]
		cylinder(model, CFrame.new(tx, 2.6, tz), 3.2, 0.25, C.white)
		cylinder(model, CFrame.new(tx, 1.4, tz), 0.4, 2.2, C.dark)
		part(model, { Size = Vector3.new(2.6, 0.05, 2.6), CFrame = CFrame.new(tx, 2.75, tz) * CFrame.Angles(0, math.pi / 4, 0), Color = C.red })
		for _, side in ipairs({ -1, 1 }) do
			local cf = CFrame.lookAt(Vector3.new(tx + side * 2.6, 1.5, tz), Vector3.new(tx, 1.5, tz))
			local chair = part(model, { Class = "Seat", Name = "DineSeat", Size = Vector3.new(1.8, 0.4, 1.8), CFrame = cf, Color = C.orange })
			chair:SetAttribute("DineSeat", true)
			part(model, { Size = Vector3.new(1.8, 2, 0.3), CFrame = cf * CFrame.new(0, 1.1, 0.85), Color = C.orange })
			for _, lx in ipairs({ -0.7, 0.7 }) do
				for _, lz in ipairs({ -0.7, 0.7 }) do
					part(model, { Size = Vector3.new(0.2, 1.3, 0.2), CFrame = cf * CFrame.new(lx, -0.8, lz), Color = C.dark })
				end
			end
		end
	end
	-- Lampen
	for _, p in ipairs({ { -5, 2 }, { 5, 2 } }) do
		local bulb = ball(model, Vector3.new(p[1], h - 0.6, p[2]), 1, C.yellow, { Material = Enum.Material.Neon })
		local light = Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1
		light.Color = Color3.fromRGB(255, 220, 160)
		light.Parent = bulb
	end
	local sign = part(model, { Name = "Sign", Size = Vector3.new(9, 1.8, 0.3), CFrame = CFrame.new(0, h + 2, 9.8), Color = C.red })
	nameGui(sign)
	iconBillboard(sign, "🍝", 2.6)
	return model
end

-- Bowlingbahn: 2 Bahnen, Pins/Kugeln/Anzeigetafeln bleiben Platzhalter (werden bewegt)
builders.BowlingAlley = function()
	local model = newModel("BowlingAlley")
	part(model, { Size = Vector3.new(23.6, 0.4, 39.6), CFrame = CFrame.new(0, 0.2, 0), Color = Color3.fromRGB(90, 70, 140) })
	-- Seiten- und Rückwand, buntes Dach
	for _, x in ipairs({ -11.6, 11.6 }) do
		part(model, { Size = Vector3.new(0.4, 6, 39.6), CFrame = CFrame.new(x, 3.4, 0), Color = C.purple })
		part(model, { Size = Vector3.new(0.5, 0.4, 39.6), CFrame = CFrame.new(x, 6.5, 0), Color = C.pink, Material = Enum.Material.Neon })
	end
	part(model, { Size = Vector3.new(23.6, 9, 0.4), CFrame = CFrame.new(0, 4.9, -19.6), Color = C.dark })
	part(model, { Size = Vector3.new(24.4, 0.5, 30), CFrame = CFrame.new(0, 9.6, -5), Color = C.purple })
	for i = 0, 5 do
		part(model, { Size = Vector3.new(24.4, 0.2, 0.6), CFrame = CFrame.new(0, 9.3, -18 + i * 5.5), Color = RAINBOW[i + 1], Material = Enum.Material.Neon })
	end
	for _, laneX in ipairs({ -5.5, 5.5 }) do
		local lane = (laneX < 0) and 1 or 2
		-- Bahn mit Rinnen
		part(model, { Name = "LaneFloor", Size = Vector3.new(4, 0.2, 30), CFrame = CFrame.new(laneX, 0.5, -1.5), Color = Color3.fromRGB(230, 190, 130), Material = Enum.Material.Wood })
		for _, side in ipairs({ -1, 1 }) do
			part(model, { Size = Vector3.new(0.8, 0.15, 30), CFrame = CFrame.new(laneX + side * 2.4, 0.42, -1.5), Color = C.grey })
			part(model, { Size = Vector3.new(0.3, 0.8, 30), CFrame = CFrame.new(laneX + side * 3, 0.8, -1.5), Color = C.white })
		end
		part(model, { Size = Vector3.new(4.6, 0.25, 0.25), CFrame = CFrame.new(laneX, 0.62, 13), Color = C.red })
		-- Pins (Dreieck, Kopfpin vorne)
		local index = 0
		for row = 0, 3 do
			for k = 0, row do
				index = index + 1
				local px = laneX + (k - row / 2) * 0.95
				local pz = -12.5 - row * 0.85
				local pin = part(model, {
					Class = "Part", Name = "BowlingPin", Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(1.5, 0.5, 0.5), CFrame = upright(px, 1.35, pz), Color = C.white, CanCollide = false,
				})
				pin:SetAttribute("Lane", lane)
				pin:SetAttribute("Index", index)
			end
		end
		-- Kugel
		local ball_ = part(model, { Name = "BowlingBall", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), CFrame = CFrame.new(laneX, 1.15, 15.5), Color = (lane == 1) and C.blue or C.pink, CanCollide = false })
		ball_:SetAttribute("Lane", lane)
		-- Startfeld (dort erscheinen die Knöpfe)
		local start = part(model, { Name = "LaneStart" .. lane, Size = Vector3.new(4, 0.2, 3), CFrame = CFrame.new(laneX, 0.5, 16.5), Color = C.yellow })
		start:SetAttribute("Lane", lane)
		-- Anzeigetafel
		local board = part(model, { Name = "ScoreBoard", Size = Vector3.new(7, 4, 0.3), CFrame = CFrame.new(laneX, 7, -19.2), Color = C.black })
		board:SetAttribute("Lane", lane)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Score"
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		local text = Instance.new("TextLabel")
		text.Name = "Label"
		text.BackgroundTransparency = 1
		text.Size = UDim2.new(1, -16, 1, -12)
		text.Position = UDim2.new(0, 8, 0, 6)
		text.TextScaled = true
		text.Font = Enum.Font.FredokaOne
		text.TextColor3 = Color3.fromRGB(255, 240, 120)
		text.Text = "🎳"
		text.Parent = gui
		gui.Parent = board
	end
	-- Kugelrückgabe und Bänke
	part(model, { Size = Vector3.new(2, 1.2, 4), CFrame = CFrame.new(0, 1, 16), Color = C.dark })
	for _, x in ipairs({ -8, 8 }) do
		part(model, { Size = Vector3.new(4, 1, 1.6), CFrame = CFrame.new(x, 0.9, 18.6), Color = C.orange })
	end
	local sign = part(model, { Name = "Sign", Size = Vector3.new(10, 2, 0.3), CFrame = CFrame.new(0, 11, 14), Color = C.pink })
	nameGui(sign)
	iconBillboard(sign, "🎳", 3)
	return model
end

builders.Cafe = function()
	return buildStall("Cafe", C.brown, C.cream, "☕", function(model)
		cylinder(model, CFrame.new(-1.8, 7.5, -1), 1.8, 1.6, C.white)
		cylinder(model, CFrame.new(-1.8, 8.35, -1), 1.6, 0.15, C.brown)
		part(model, { Size = Vector3.new(0.3, 1, 0.9), CFrame = CFrame.new(-0.75, 7.5, -1), Color = C.white })
		ball(model, Vector3.new(-1.8, 9.2, -1), 0.6, C.white, { Transparency = 0.4 })
	end)
end

builders.FerrisWheel = function()
	local model = newModel("FerrisWheel")
	part(model, { Size = Vector3.new(22, 0.6, 14), CFrame = CFrame.new(0, 0.3, 0), Color = C.cream })
	-- A-Gestelle
	for _, z in ipairs({ -3.4, 3.4 }) do
		beam(model, Vector3.new(-8, 0.5, z * 1.4), FERRIS_HUB + Vector3.new(0, 0, z), 1, C.white)
		beam(model, Vector3.new(8, 0.5, z * 1.4), FERRIS_HUB + Vector3.new(0, 0, z), 1, C.white)
	end
	local hubCF = CFrame.new(FERRIS_HUB)
	local wheel = subModel(model, "Wheel", hubCF)
	-- Achse entlang Z
	part(wheel, {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(7.2, 1.8, 1.8),
		CFrame = hubCF * CFrame.Angles(0, math.pi / 2, 0),
		Color = C.yellow,
	})
	local segments = 16
	for _, z in ipairs({ -2, 2 }) do
		for i = 0, segments - 1 do
			local a1 = i / segments * math.pi * 2
			local a2 = (i + 1) / segments * math.pi * 2
			local p1 = FERRIS_HUB + Vector3.new(math.cos(a1) * FERRIS_RADIUS, math.sin(a1) * FERRIS_RADIUS, z)
			local p2 = FERRIS_HUB + Vector3.new(math.cos(a2) * FERRIS_RADIUS, math.sin(a2) * FERRIS_RADIUS, z)
			beam(wheel, p1, p2, 0.6, C.red)
			if i % 2 == 0 then
				beam(wheel, FERRIS_HUB + Vector3.new(0, 0, z), p1, 0.35, C.white)
			end
			ball(wheel, p1, 0.7, RAINBOW[(i % #RAINBOW) + 1], { Material = Enum.Material.Neon })
		end
	end
	-- Gondeln
	for i = 1, FERRIS_GONDOLAS do
		local a = (i - 1) / FERRIS_GONDOLAS * math.pi * 2
		local hang = FERRIS_HUB + Vector3.new(math.cos(a) * FERRIS_RADIUS, math.sin(a) * FERRIS_RADIUS, 0)
		local gondola = subModel(model, "Gondola" .. i, CFrame.new(hang))
		gondola:SetAttribute("Angle", a)
		local color = RAINBOW[((i - 1) % #RAINBOW) + 1]
		part(gondola, { Size = Vector3.new(0.3, 1.2, 0.3), CFrame = CFrame.new(hang + Vector3.new(0, -0.6, 0)), Color = C.dark })
		part(gondola, { Size = Vector3.new(3.6, 0.4, 3), CFrame = CFrame.new(hang + Vector3.new(0, -1.2, 0)), Color = color })
		part(gondola, { Size = Vector3.new(3.6, 0.4, 3), CFrame = CFrame.new(hang + Vector3.new(0, -4.2, 0)), Color = color })
		for _, x in ipairs({ -1.7, 1.7 }) do
			part(gondola, { Size = Vector3.new(0.2, 1.2, 3), CFrame = CFrame.new(hang + Vector3.new(x, -3.6, 0)), Color = C.white })
			local seatPos = hang + Vector3.new(x * 0.6, -3.7, 0)
			seat(gondola, CFrame.lookAt(seatPos, seatPos + Vector3.new(-x, 0, 0)), C.white)
		end
	end
	entrancePost(model, 9.6, 6.6, "🎡", C.blue)
	return model
end

-- Autoscooter-Arena (8 x 6): Physik-Wagen mit VehicleSeat
builders.BumperCars = function()
	local model, w, d = newModel("BumperCars")
	local floorW, floorD = w - 2, d - 3
	part(model, {
		Name = "ArenaFloor",
		Size = Vector3.new(floorW, 0.4, floorD),
		CFrame = CFrame.new(0, 0.2, -0.5),
		Color = C.dark,
		CustomPhysicalProperties = PhysicalProperties.new(1, 0.05, 0.6, 1, 1),
	})
	-- Banden
	local wallColor = C.yellow
	part(model, { Size = Vector3.new(floorW + 1, 2.2, 1), CFrame = CFrame.new(0, 1.1, -0.5 - floorD / 2 - 0.5), Color = wallColor })
	part(model, { Size = Vector3.new(floorW + 1, 2.2, 1), CFrame = CFrame.new(0, 1.1, -0.5 + floorD / 2 + 0.5), Color = wallColor })
	part(model, { Size = Vector3.new(1, 2.2, floorD), CFrame = CFrame.new(-floorW / 2 - 0.5, 1.1, -0.5), Color = wallColor })
	part(model, { Size = Vector3.new(1, 2.2, floorD), CFrame = CFrame.new(floorW / 2 + 0.5, 1.1, -0.5), Color = wallColor })
	-- Dach
	for _, x in ipairs({ -floorW / 2, floorW / 2 }) do
		for _, z in ipairs({ -0.5 - floorD / 2, -0.5 + floorD / 2 }) do
			cylinder(model, CFrame.new(x, 5.5, z), 0.8, 11, C.white)
		end
	end
	for i = 0, 7 do
		local color = (i % 2 == 0) and C.red or C.white
		local stripeW = (floorW + 2) / 8
		part(model, {
			Size = Vector3.new(stripeW, 0.4, floorD + 2),
			CFrame = CFrame.new(-floorW / 2 - 1 + stripeW * (i + 0.5), 11.2, -0.5),
			Color = color,
			CanCollide = false,
		})
	end
	-- Wagen
	local carColors = { C.red, C.blue, C.lime, C.orange, C.purple, C.teal }
	local index = 1
	for row = 0, 1 do
		for col = 0, 2 do
			local x = (col - 1) * 8
			local z = -0.5 + (row - 0.5) * 9
			local carCF = CFrame.new(x, 0.9, z) * CFrame.Angles(0, (row == 0) and 0 or math.pi, 0)
			local car = Instance.new("Model")
			car.Name = "Car" .. index
			local color = carColors[index]
			local chassis = part(car, {
				Name = "Chassis",
				Size = Vector3.new(3, 1, 4),
				CFrame = carCF,
				Color = color,
				CustomPhysicalProperties = PhysicalProperties.new(2, 0.05, 0.8, 1, 1),
			})
			car.PrimaryPart = chassis
			part(car, {
				Name = "Bumper",
				Size = Vector3.new(3.6, 0.6, 4.6),
				CFrame = carCF * CFrame.new(0, -0.1, 0),
				Color = C.black,
				CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.05, 1, 1, 1),
			})
			part(car, {
				Name = "Pole",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(5, 0.25, 0.25),
				CFrame = carCF * CFrame.new(0, 3, 1.6) * CFrame.Angles(0, 0, math.pi / 2),
				Color = C.grey,
				CanCollide = false,
				Massless = true,
			})
			local vs = part(car, {
				Class = "VehicleSeat",
				Name = "Seat",
				Size = Vector3.new(1.8, 0.5, 1.8),
				CFrame = carCF * CFrame.new(0, 0.75, 0.4),
				Color = C.white,
				CanTouch = false,
				HeadsUpDisplay = false,
				MaxSpeed = 0,
				Torque = 0,
				Massless = true,
			})
			vs:SetAttribute("RideSeat", true)
			for _, child in ipairs(car:GetChildren()) do
				if child:IsA("BasePart") and child ~= chassis then
					local weld = Instance.new("WeldConstraint")
					weld.Part0 = chassis
					weld.Part1 = child
					weld.Parent = chassis
				end
			end
			car.Parent = model
			index = index + 1
		end
	end
	entrancePost(model, w / 2 - 1.2, d / 2 - 0.8, "🚗", C.orange)
	return model
end

-- Holzachterbahn (14 x 10): Zug fährt entlang CoasterTrack
builders.WoodenCoaster = function()
	local model = newModel("WoodenCoaster")
	local track = CoasterTrack.Get()
	local samples = track.samples
	local trackFolder = Instance.new("Model")
	trackFolder.Name = "Track"
	trackFolder.Parent = model
	for i = 1, #samples do
		local a = samples[i].pos
		local b = samples[(i % #samples) + 1].pos
		local length = (b - a).Magnitude + 0.15
		local bedCF = CFrame.lookAt((a + b) / 2, b)
		part(trackFolder, { Size = Vector3.new(3, 0.4, length), CFrame = bedCF, Color = C.wood, Material = Enum.Material.WoodPlanks })
		part(trackFolder, { Size = Vector3.new(0.35, 0.35, length), CFrame = bedCF * CFrame.new(-1.1, 0.35, 0), Color = C.red, Material = Enum.Material.Metal })
		part(trackFolder, { Size = Vector3.new(0.35, 0.35, length), CFrame = bedCF * CFrame.new(1.1, 0.35, 0), Color = C.red, Material = Enum.Material.Metal })
		if i % 2 == 0 and a.Y > 2.6 then
			local h = a.Y - 0.2
			part(trackFolder, { Size = Vector3.new(0.7, h, 0.7), CFrame = CFrame.new(a.X, h / 2, a.Z), Color = C.wood, Material = Enum.Material.Wood })
		end
	end
	-- Station
	part(model, { Size = Vector3.new(28, 1.8, 4), CFrame = CFrame.new(-6, 0.9, 17.4), Color = C.wood, Material = Enum.Material.WoodPlanks })
	for _, x in ipairs({ -19, -6, 7 }) do
		part(model, { Size = Vector3.new(0.6, 8, 0.6), CFrame = CFrame.new(x, 5.8, 19), Color = C.white })
		part(model, { Size = Vector3.new(0.6, 8, 0.6), CFrame = CFrame.new(x, 5.8, 11.6), Color = C.white })
	end
	part(model, { Size = Vector3.new(28, 0.6, 9), CFrame = CFrame.new(-6, 10, 15.2), Color = C.red })
	-- Zug: 4 Wagen mit je 2 Sitzen hintereinander
	local carColors = { C.red, C.yellow, C.blue, C.lime }
	for i = 1, 4 do
		local car = subModel(model, "Car" .. i, CFrame.new(0, 0, 0))
		part(car, { Size = Vector3.new(2.6, 1, 3.6), CFrame = CFrame.new(0, 0, 0), Color = carColors[i] })
		part(car, { Size = Vector3.new(2.6, 1, 0.3), CFrame = CFrame.new(0, 0.8, -1.7), Color = C.white })
		seat(car, CFrame.new(0, 0.6, -0.8), C.black)
		seat(car, CFrame.new(0, 0.6, 0.9), C.black)
		car:SetAttribute("Index", i)
	end
	entrancePost(model, -6, 19.4, "🎢", C.red)
	return model
end

-- Kartbahn (16 x 12, Robux-Special): Strecke mit Banden, 6 Karts, Boxen, Tribüne, Bestzeiten-Tafel
local function buildKart(parent, index, cf)
	local D = KartTrack.DIM
	local P = KartTrack.PROP
	local kart = Instance.new("Model")
	kart.Name = "Kart" .. index
	kart:SetAttribute("Kart", true)
	kart:SetAttribute("Index", index)
	local chassis = part(kart, {
		Name = "Chassis",
		Size = Vector3.new(D.KART_W, D.KART_H, D.KART_L),
		CFrame = cf,
		Color = C.dark,
		CustomPhysicalProperties = PhysicalProperties.new(1.2, 0, 0, 100, 1),
	})
	kart.PrimaryPart = chassis
	local paint = RAINBOW[((index - 1) % #RAINBOW) + 1]
	local function paintPart(props, offset)
		props.Color = props.Color or paint
		props.CFrame = cf * offset
		local p = part(kart, props)
		return p
	end
	-- Karosserie (wird mit dem Skin umgefärbt); alle Maße x PROP
	local nose = paintPart({ Class = "WedgePart", Name = "Paint", Size = Vector3.new(2.4, 0.8, 1.6) * P }, CFrame.new(0, 0.6 * P, -2.2 * P))
	nose:SetAttribute("KartSkin", true)
	for _, x in ipairs({ -1.35, 1.35 }) do
		local pod = paintPart({ Name = "Paint", Size = Vector3.new(0.5, 0.6, 2.6) * P }, CFrame.new(x * P, 0.55 * P, 0.2 * P))
		pod:SetAttribute("KartSkin", true)
	end
	local back = paintPart({ Name = "Paint", Size = Vector3.new(2.6, 0.9, 0.5) * P }, CFrame.new(0, 0.7 * P, 2.3 * P))
	back:SetAttribute("KartSkin", true)
	paintPart({ Size = Vector3.new(1.2, 0.8, 0.9) * P, Color = C.grey, Material = Enum.Material.Metal }, CFrame.new(0, 0.75 * P, 1.7 * P)) -- Motor
	paintPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 0.9, 0.9) * P, Color = C.black }, CFrame.new(0, 1.15 * P, -0.9 * P) * CFrame.Angles(math.rad(60), math.pi / 2, 0)) -- Lenkrad
	-- Räder: Reifen + Felge (Mitte genau auf der Achse, siehe KartTrack.DIM)
	for _, x in ipairs({ -D.WHEEL_X, D.WHEEL_X }) do
		for _, z in ipairs({ D.WHEEL_Z_FRONT, D.WHEEL_Z_REAR }) do
			local d = D.WHEEL_R * 2
			local tire = paintPart({ Name = "Tire", Shape = Enum.PartType.Cylinder, Size = Vector3.new(D.WHEEL_W, d, d), Color = C.black }, CFrame.new(x, D.WHEEL_Y, z))
			tire:SetAttribute("KartTire", true)
			local rim = paintPart({ Name = "Rim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(D.WHEEL_W + 0.05, d * 0.5, d * 0.5), Color = C.white }, CFrame.new(x, D.WHEEL_Y, z))
			rim:SetAttribute("KartRim", true)
		end
	end
	local vs = part(kart, {
		Class = "VehicleSeat",
		Name = "Seat",
		Size = Vector3.new(1.6, 0.4, 1.6) * P,
		CFrame = cf * CFrame.new(0, D.SEAT_Y, D.SEAT_Z),
		Color = C.black,
		CanTouch = false,
		HeadsUpDisplay = false,
		MaxSpeed = 0,
		Torque = 0,
		Massless = true,
	})
	vs:SetAttribute("KartSeat", true)
	for _, child in ipairs(kart:GetChildren()) do
		if child:IsA("BasePart") and child ~= chassis then
			child.Massless = true
			if child ~= vs then
				child.CanCollide = false
			end
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = chassis
			weld.Part1 = child
			weld.Parent = chassis
		end
	end
	kart.Parent = parent
	return kart
end

builders.KartTrack = function()
	local D = KartTrack.DIM
	local model = newModel("KartTrack")
	part(model, { Name = "Grass", Size = Vector3.new(KartTrack.SIZE.X, 0.2, KartTrack.SIZE.Z), CFrame = CFrame.new(0, 0.1, 0), Color = C.lime, Material = Enum.Material.Grass })
	-- gepflasterter Vorplatz vorne über die ganze Breite (Eingang + Tuning-Kiosk)
	local front = -KartTrack.SIZE.Z / 2
	local plazaD = D.PLAZA_Z - front
	part(model, { Name = "Plaza", Size = Vector3.new(KartTrack.SIZE.X, 0.25, plazaD), CFrame = CFrame.new(0, 0.13, front + plazaD / 2), Color = Color3.fromRGB(205, 195, 180), Material = Enum.Material.Pavement })
	local W = KartTrack.WIDTH
	local samples = KartTrack.Samples()
	-- Asphalt + Randsteine
	local asphalt = Instance.new("Model")
	asphalt.Name = "Asphalt"
	asphalt.Parent = model
	local slick = PhysicalProperties.new(1, 0.05, 0, 1, 1)
	for i, smp in ipairs(samples) do
		local nextS = samples[(i % #samples) + 1]
		local a, b = smp.pos, nextS.pos
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt(Vector3.new(mid.X, 0.2, mid.Z), Vector3.new(b.X, 0.2, b.Z))
		part(asphalt, { Name = "Road", Size = Vector3.new(W, 0.3, len + 0.8), CFrame = cf, Color = Color3.fromRGB(70, 70, 80), Material = Enum.Material.Asphalt, CustomPhysicalProperties = slick })
		local kerb = (i % 2 == 0) and C.red or C.white
		for _, side in ipairs({ -1, 1 }) do
			part(asphalt, { Name = "Kerb", Size = Vector3.new(0.6, 0.32, len + 0.4), CFrame = cf * CFrame.new(side * (W / 2 - 0.3), 0.01, 0), Color = kerb, CustomPhysicalProperties = slick })
		end
	end
	-- Banden innen und außen
	local barriers = Instance.new("Model")
	barriers.Name = "Barriers"
	barriers.Parent = model
	for _, side in ipairs({ -1, 1 }) do
		local pts = KartTrack.BarrierPoints(side)
		for i = 1, #pts, 2 do
			local a = pts[i]
			local b = pts[((i + 1) % #pts) + 1]
			local len = (b - a).Magnitude
			if len > 0.2 then
				local mid = (a + b) / 2
				local color = (math.floor(i / 2) % 2 == 0) and C.red or C.white
				part(barriers, {
					Name = "Barrier",
					Size = Vector3.new(D.BARRIER_T, D.BARRIER_H, len + 0.4),
					CFrame = CFrame.lookAt(Vector3.new(mid.X, 0.15 + D.BARRIER_H / 2, mid.Z), Vector3.new(b.X, 0.15 + D.BARRIER_H / 2, b.Z)),
					Color = color,
					CustomPhysicalProperties = PhysicalProperties.new(1, 0.1, 0.3, 1, 1),
				})
			end
		end
	end
	-- Start/Ziel: Schachbrett-Linie und Startampel-Portal
	local startPos, startDir = KartTrack.At(0)
	local startCF = CFrame.lookAt(startPos + Vector3.new(0, 0.37, 0), startPos + Vector3.new(0, 0.37, 0) + startDir)
	for k = 0, 9 do
		for row = 0, 1 do
			part(model, {
				Size = Vector3.new(W / 10, 0.02, 0.6),
				CFrame = startCF * CFrame.new(-W / 2 + W / 20 + k * W / 10, 0, -0.3 + row * 0.6),
				Color = ((k + row) % 2 == 0) and C.black or C.white,
				CanCollide = false,
			})
		end
	end
	local gantry = Instance.new("Model")
	gantry.Name = "StartGantry"
	gantry.Parent = model
	for _, side in ipairs({ -1, 1 }) do
		part(gantry, { Size = Vector3.new(0.75, D.GANTRY_H, 0.75), CFrame = startCF * CFrame.new(side * D.GANTRY_POST_X, D.GANTRY_H / 2 - 0.3, 0), Color = C.grey, Material = Enum.Material.Metal })
	end
	local bar = part(gantry, { Name = "GantryBar", Size = Vector3.new(D.GANTRY_POST_X * 2 + 0.6, 1.5, 1), CFrame = startCF * CFrame.new(0, D.GANTRY_BAR_Y, 0), Color = C.dark })
	nameGui(bar)
	for k = 1, 3 do
		part(gantry, {
			Name = "StartLight" .. k,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.1, 1.1, 1.1),
			CFrame = startCF * CFrame.new((k - 2) * 1.75, D.GANTRY_BAR_Y, -0.65),
			Color = C.dark,
			Material = Enum.Material.Neon,
		})
	end

	-- Boxen mit Tuning-Werkstatt
	local pit = KartTrack.PIT_GARAGE
	local garage = Instance.new("Model")
	garage.Name = "PitGarage"
	garage.Parent = model
	local gw, gd = pit.maxX - pit.minX, pit.maxZ - pit.minZ
	local gx, gz = (pit.minX + pit.maxX) / 2, (pit.minZ + pit.maxZ) / 2
	part(garage, { Size = Vector3.new(gw, 0.3, gd), CFrame = CFrame.new(gx, 0.35, gz), Color = C.grey })
	local GH = D.GARAGE_H
	part(garage, { Size = Vector3.new(gw, GH, 0.4), CFrame = CFrame.new(gx, GH / 2 + 0.2, pit.maxZ - 0.2), Color = C.white })
	part(garage, { Size = Vector3.new(gw + 0.6, 0.5, gd + 0.8), CFrame = CFrame.new(gx, GH + 0.4, gz - 0.2), Color = C.red })
	for k = 0, 3 do
		part(garage, { Size = Vector3.new(0.4, GH, gd), CFrame = CFrame.new(pit.minX + k * gw / 3, GH / 2 + 0.2, gz), Color = C.white })
	end
	for k = 0, 2 do
		part(garage, { Size = Vector3.new(gw / 3 - 1, 0.75, 0.2), CFrame = CFrame.new(pit.minX + (k + 0.5) * gw / 3, GH - 0.3, pit.minZ + 0.1), Color = RAINBOW[k * 2 + 1] })
	end
	local shopPos = KartTrack.TUNING_SHOP
	local P = KartTrack.PROP
	local shop = part(garage, { Name = "TuningShop", Size = Vector3.new(3, 2.2, 1.4) * P, CFrame = CFrame.new(shopPos.X, 1.1 * P + 0.5, shopPos.Z + 1), Color = C.orange })
	iconBillboard(shop, "🔧", 3)
	part(garage, { Size = Vector3.new(1.6, 1.6, 1.6) * P, CFrame = CFrame.new(shopPos.X - 4.5 * P, 0.8 * P + 0.5, shopPos.Z + 1), Color = C.black }) -- Reifenstapel
	-- Werkstatt-Kiosk außen am Eingang (ohne über die Bande zu müssen)
	local kiosk = part(model, { Name = "TuningKiosk", Size = Vector3.new(D.KIOSK_W, D.KIOSK_H, D.KIOSK_D), CFrame = CFrame.new(KartTrack.TUNING_KIOSK.X, D.KIOSK_H / 2 + 0.2, KartTrack.TUNING_KIOSK.Z), Color = C.orange })
	iconBillboard(kiosk, "🔧", 3)

	-- Tribüne (3 Reihen, Blick auf die Startgerade)
	local gs = KartTrack.GRANDSTAND
	local stand = Instance.new("Model")
	stand.Name = "Grandstand"
	stand.Parent = model
	local sx = (gs.minX + gs.maxX) / 2
	for r = 0, gs.rows - 1 do
		local z = gs.minZ + 1 + r * D.STAND_ROW_D
		local h = D.STAND_STEP0 + r * D.STAND_STEP
		part(stand, { Size = Vector3.new(gs.maxX - gs.minX, h, D.STAND_ROW_D), CFrame = CFrame.new(sx, h / 2 + 0.2, z), Color = C.grey })
		for c = 0, gs.perRow - 1 do
			local x = gs.minX + 1.4 + c * ((gs.maxX - gs.minX - 2.8) / (gs.perRow - 1))
			local pos = Vector3.new(x, h + 0.45, z - 0.2)
			local st = part(stand, {
				Class = "Seat",
				Name = "StandSeat",
				Size = Vector3.new(1.6, 0.4, 1.4),
				CFrame = CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1)),
				Color = RAINBOW[((c + r) % #RAINBOW) + 1],
			})
			st:SetAttribute("Spectator", true)
		end
	end
	for _, x in ipairs({ gs.minX, gs.maxX }) do
		part(stand, { Size = Vector3.new(0.6, D.STAND_ROOF_Y, 0.6), CFrame = CFrame.new(x, D.STAND_ROOF_Y / 2, gs.maxZ), Color = C.white })
	end
	part(stand, { Size = Vector3.new(gs.maxX - gs.minX + 1, 0.4, gs.maxZ - gs.minZ + 1), CFrame = CFrame.new(sx, D.STAND_ROOF_Y, (gs.minZ + gs.maxZ) / 2) * CFrame.Angles(math.rad(-8), 0, 0), Color = C.blue })

	-- Bestzeiten-Würfel auf einem Mast (von allen 4 Seiten lesbar)
	local lb = KartTrack.LEADERBOARD
	local cube = KartTrack.LEADERBOARD_SIZE
	part(model, { Name = "LeaderboardMast", Size = Vector3.new(0.8, lb.Y - cube / 2, 0.8), CFrame = CFrame.new(lb.X, (lb.Y - cube / 2) / 2, lb.Z), Color = C.grey, Material = Enum.Material.Metal })
	local board = part(model, { Name = "Leaderboard", Size = Vector3.new(cube, cube, cube), CFrame = CFrame.new(lb.X, lb.Y, lb.Z), Color = C.dark })
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }) do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Board" .. face.Name
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, -24, 1, -24)
		label.Position = UDim2.new(0, 12, 0, 12)
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.Text = "🏆"
		label.Parent = gui
		gui.Parent = board
	end

	-- 6 Karts in der Startaufstellung
	for i, gridCF in ipairs(KartTrack.GRID) do
		buildKart(model, i, gridCF * CFrame.new(0, D.KART_RIDE, 0))
	end
	entrancePost(model, KartTrack.ENTRANCE.X, KartTrack.ENTRANCE.Z, "🏎️", C.red)
	return model
end

-- Himmels-Kettenkarussell (6 x 6, Robux-Special): Träger fährt hoch und dreht sich, Gondeln schwingen aus
builders.ChainTower = function()
	local model = newModel("ChainTower")
	cylinder(model, CFrame.new(0, 0.3, 0), 22, 0.6, C.cream)
	cylinder(model, CFrame.new(0, 0.65, 0), 20, 0.1, C.purple)
	-- Turm mit Lichtringen und Spitze
	cylinder(model, CFrame.new(0, 15, 0), 2.4, 30, C.white)
	for y = 4, 28, 4 do
		cylinder(model, CFrame.new(0, y, 0), 2.7, 0.4, C.yellow, { Material = Enum.Material.Neon })
	end
	cylinder(model, CFrame.new(0, 30.4, 0), 4.5, 0.8, C.purple)
	local tip = part(model, { Class = "WedgePart", Size = Vector3.new(0.4, 3, 2), CFrame = CFrame.new(0, 32.3, 0), Color = C.yellow })
	tip.CFrame = CFrame.new(0, 32.3, 0)
	ball(model, Vector3.new(0, 34, 0), 1.2, C.yellow, { Material = Enum.Material.Neon })

	-- Träger (Pivot = Unterkante, y 8 in Ruhe)
	local carrier = subModel(model, "Carrier", CFrame.new(0, 8, 0))
	cylinder(carrier, CFrame.new(0, 9, 0), 3.6, 2, C.purple)
	local roof = cylinder(carrier, CFrame.new(0, 9.6, 0), 20, 0.8, C.blue)
	roof.Name = "Roof"
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local color = RAINBOW[(i % #RAINBOW) + 1]
		local flap = part(carrier, { Size = Vector3.new(5.2, 0.3, 1.2), Color = color })
		flap.CFrame = CFrame.new(math.cos(a) * 10, 9.2, math.sin(a) * 10) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(math.rad(-25), 0, 0)
		ball(carrier, Vector3.new(math.cos(a) * 9.6, 10.2, math.sin(a) * 9.6), 0.5, C.yellow, { Material = Enum.Material.Neon })
	end
	cylinder(carrier, CFrame.new(0, 10.4, 0), 12, 0.8, C.pink)

	-- 12 Gondeln an Ketten (Pivot = Aufhängepunkt, Radius 9, lokale +X zeigt nach innen)
	for i = 1, 12 do
		local a = (i - 1) / 12 * math.pi * 2
		local hang = Vector3.new(math.cos(a) * 9, 8, math.sin(a) * 9)
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		local pivotCF = CFrame.lookAt(hang, hang + tangent)
		local swing = subModel(model, "Swing" .. i, pivotCF)
		swing:SetAttribute("Angle", a)
		local color = RAINBOW[((i - 1) % #RAINBOW) + 1]
		for _, x in ipairs({ -0.5, 0.5 }) do
			part(swing, { Size = Vector3.new(0.12, 5, 0.12), CFrame = pivotCF * CFrame.new(x, -2.5, 0), Color = C.grey, Material = Enum.Material.Metal })
		end
		part(swing, { Size = Vector3.new(1.6, 0.3, 1.5), CFrame = pivotCF * CFrame.new(0, -5.2, 0), Color = color })
		part(swing, { Size = Vector3.new(1.6, 1.4, 0.25), CFrame = pivotCF * CFrame.new(0, -4.6, 0.7), Color = color })
		part(swing, { Size = Vector3.new(0.8, 0.2, 0.3), CFrame = pivotCF * CFrame.new(0, -5.3, -1), Color = C.white })
		seat(swing, pivotCF * CFrame.new(0, -5.5, 0) * CFrame.new(0, 0.5, 0), color)
	end
	entrancePost(model, 11, 11, "🌀", C.purple)
	return model
end

-- Schaukelschiff (4 x 6): Boot pendelt um die Achse in 14 Studs Höhe
builders.SwingShip = function()
	local model = newModel("SwingShip")
	part(model, { Size = Vector3.new(16, 0.4, 24), CFrame = CFrame.new(0, 0.2, 0), Color = C.cream })
	-- A-Gestelle links/rechts
	for _, x in ipairs({ -7, 7 }) do
		for _, z in ipairs({ -6, 6 }) do
			beam(model, Vector3.new(x, 0.4, z), Vector3.new(x, 14, 0), 0.8, C.red)
		end
		cylinder(model, CFrame.new(x, 14, 0), 1.4, 1.4, C.yellow)
	end
	part(model, { Size = Vector3.new(14, 0.6, 0.6), CFrame = CFrame.new(0, 14, 0), Color = C.grey, Material = Enum.Material.Metal })

	local boat = subModel(model, "Boat", CFrame.new(0, 14, 0))
	-- Rumpf
	part(boat, { Size = Vector3.new(5, 1.2, 14), CFrame = CFrame.new(0, 2.1, 0), Color = C.wood, Material = Enum.Material.WoodPlanks })
	for _, x in ipairs({ -2.4, 2.4 }) do
		part(boat, { Size = Vector3.new(0.3, 1.8, 15), CFrame = CFrame.new(x, 3, 0), Color = C.brown })
	end
	for _, z in ipairs({ -8, 8 }) do
		local bow = part(boat, { Class = "WedgePart", Size = Vector3.new(5, 3.4, 2.4), Color = C.brown })
		bow.CFrame = CFrame.new(0, 3.2, z) * CFrame.Angles(0, (z < 0) and 0 or math.pi, 0)
	end
	-- Galionsfigur-Stern und Wimpel
	ball(boat, Vector3.new(0, 5.2, -9), 1, C.yellow, { Material = Enum.Material.Neon })
	ball(boat, Vector3.new(0, 5.2, 9), 1, C.yellow, { Material = Enum.Material.Neon })
	-- Arme zur Achse
	for _, x in ipairs({ -2, 2 }) do
		for _, z in ipairs({ -6, 6 }) do
			beam(boat, Vector3.new(x, 3, z), Vector3.new(x * 2.2, 14, 0), 0.5, C.grey)
		end
	end
	-- Sitzreihen, Blick zur Bootsmitte
	for _, z in ipairs({ -6, -3, 3, 6 }) do
		for _, x in ipairs({ -1.2, 1.2 }) do
			local pos = Vector3.new(x, 3.3, z)
			seat(boat, CFrame.lookAt(pos, Vector3.new(x, 3.3, 0)), C.blue)
		end
		part(boat, { Size = Vector3.new(4.4, 0.3, 0.4), CFrame = CFrame.new(0, 4, z + ((z < 0) and 0.9 or -0.9)), Color = C.yellow })
	end
	entrancePost(model, 7, 11, "⛵", C.blue)
	return model
end

-- Frosch-Hüpfturm (3 x 3): Sitzring hüpft am Mast hoch
builders.JumpTower = function()
	local model = newModel("JumpTower")
	cylinder(model, CFrame.new(0, 0.3, 0), 11, 0.6, C.lime)
	cylinder(model, CFrame.new(0, 7.3, 0), 1.6, 14, C.green)
	-- Froschkopf oben
	ball(model, Vector3.new(0, 15, 0), 3.4, C.lime)
	for _, x in ipairs({ -0.9, 0.9 }) do
		ball(model, Vector3.new(x, 16.4, -0.8), 1.2, C.white)
		ball(model, Vector3.new(x, 16.5, -1.3), 0.5, C.black)
	end
	part(model, { Size = Vector3.new(1.8, 0.2, 0.2), CFrame = CFrame.new(0, 14.4, -1.65), Color = C.red })
	-- Seerosen-Deko am Boden
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.4
		cylinder(model, CFrame.new(math.cos(a) * 4.6, 0.65, math.sin(a) * 4.6), 1.8, 0.1, C.green)
	end

	local ring = subModel(model, "Ring", CFrame.new(0, 1.5, 0))
	cylinder(ring, CFrame.new(0, 1.5, 0), 2.4, 1.6, C.yellow)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local pos = Vector3.new(0, 1.5, 0) + dir * 3.2
		beam(ring, Vector3.new(0, 1.5, 0), pos, 0.4, C.green)
		part(ring, { Size = Vector3.new(1.6, 0.4, 1.4), CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.new(0, -0.3, 0), Color = C.lime })
		part(ring, { Size = Vector3.new(1.6, 1.6, 0.3), CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.new(0, 0.5, 0.75), Color = RAINBOW[(i % #RAINBOW) + 1] })
		seat(ring, CFrame.lookAt(pos, pos + dir), C.lime)
	end
	entrancePost(model, 5, 5, "🐸", C.lime)
	return model
end

-- Inferno Drop (4 x 4, Robux-Special): Gondelring fährt am Turm hoch und fällt
builders.InfernoDrop = function()
	local model = newModel("InfernoDrop")
	cylinder(model, CFrame.new(0, 0.3, 0), 15.5, 0.6, C.rock)
	cylinder(model, CFrame.new(0, 0.65, 0), 11, 0.1, C.lava, { Material = Enum.Material.Neon })
	-- Vulkanfelsen im Kreis
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local h = 3 + (i % 3) * 1.6
		local rock = part(model, { Size = Vector3.new(3, h, 2), Color = (i % 2 == 0) and C.rock or C.brown })
		rock.CFrame = CFrame.new(math.cos(a) * 6.4, h / 2, math.sin(a) * 6.4) * CFrame.Angles(0, -a, math.rad(8))
	end
	-- Turm
	cylinder(model, CFrame.new(0, 20, 0), 2.6, 40, C.dark)
	for y = 5, 37, 5 do
		cylinder(model, CFrame.new(0, y, 0), 2.8, 0.5, C.lava, { Material = Enum.Material.Neon })
	end
	local cap = cylinder(model, CFrame.new(0, 40.6, 0), 4, 1.2, C.red, { Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Color = C.lava
	light.Range = 24
	light.Brightness = 2
	light.Parent = cap
	-- Gondelring
	local carCF = CFrame.new(0, 1.6, 0)
	local car = subModel(model, "Car", carCF)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local pos = Vector3.new(0, 1.6, 0) + dir * 2.6
		part(car, { Size = Vector3.new(1.6, 0.5, 1.4), CFrame = CFrame.lookAt(pos - dir * 0.6, pos + dir), Color = C.black })
		part(car, { Size = Vector3.new(1.6, 2.2, 0.3), CFrame = CFrame.lookAt(pos - dir * 0.6, pos + dir) * CFrame.new(0, 1, 0.8), Color = C.orange })
		seat(car, CFrame.lookAt(pos, pos + dir), C.orange)
	end
	entrancePost(model, 6.6, 7.2, "🌋", C.lava)
	return model
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------

-- Deko etwas größer darstellen (Grundfläche bleibt gleich, Baumkronen dürfen überstehen)
local DECO_SCALE = {
	TreeOak = 1.9, TreePine = 2, TreePalm = 1.9, TreeCherry = 1.9,
	Lamp = 1.4, Bench = 1.15, Bin = 1.2, FlowerBed = 1.1,
}

---------------------------------------------------------------------------
-- Park-Maskottchen (Platzhalter; Gelenk-Untermodelle für die Lauf-Animation)
-- Füße bei y = 0, Blick nach -Z. Jedes Körperteil ist ein Untermodell mit PrimaryPart "Joint":
-- Hüfte y 2.2 (x ±0.8), Schultern y 4.6 (x ±1.6), Hals y 5.4, Torso-Gelenk Hüftmitte y 2.2.
---------------------------------------------------------------------------
local function limb(parent, name, jointPos)
	local m = Instance.new("Model")
	m.Name = name
	local j = part(m, {
		Name = "Joint",
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.new(jointPos),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	m.PrimaryPart = j
	m.Parent = parent
	return m
end

local function buildMascot(itemId, look)
	local model = newModel(itemId)
	local torso = limb(model, "Torso", Vector3.new(0, 2.2, 0))
	local head = limb(model, "Head", Vector3.new(0, 5.4, 0))
	local armL = limb(model, "ArmL", Vector3.new(-1.6, 4.6, 0))
	local armR = limb(model, "ArmR", Vector3.new(1.6, 4.6, 0))
	local legL = limb(model, "LegL", Vector3.new(-0.8, 2.2, 0))
	local legR = limb(model, "LegR", Vector3.new(0.8, 2.2, 0))

	-- Körper: runder Bauch
	ball(torso, Vector3.new(0, 3.6, 0), 3.4, look.body, { Name = "Body" })
	ball(torso, Vector3.new(0, 3.4, -0.9), 2.2, look.belly, { Name = "Belly" })
	-- Beine + Schuhe
	for _, leg in ipairs({ { legL, -0.8 }, { legR, 0.8 } }) do
		cylinder(leg[1], CFrame.new(leg[2], 1.3, 0), 0.9, 1.8, look.leg)
		part(leg[1], { Size = Vector3.new(1.2, 0.6, 1.6), CFrame = CFrame.new(leg[2], 0.3, -0.2), Color = look.shoe })
	end
	-- Arme + Handschuhe
	for _, arm in ipairs({ { armL, -1.6, -1 }, { armR, 1.6, 1 } }) do
		local a = part(arm[1], { Size = Vector3.new(0.8, 2, 0.8), Color = look.body })
		a.CFrame = CFrame.new(arm[2] + arm[3] * 0.25, 3.7, 0) * CFrame.Angles(0, 0, arm[3] * math.rad(12))
		ball(arm[1], Vector3.new(arm[2] + arm[3] * 0.45, 2.6, 0), 1, look.glove)
	end
	-- Kopf
	ball(head, Vector3.new(0, 6.9, 0), 3, look.head, { Name = "Face" })
	for _, x in ipairs({ -0.55, 0.55 }) do
		ball(head, Vector3.new(x, 7.2, -1.3), 0.6, C.white)
		ball(head, Vector3.new(x, 7.2, -1.55), 0.32, C.black)
	end
	ball(head, Vector3.new(-0.95, 6.6, -1.1), 0.45, C.pink) -- Bäckchen
	ball(head, Vector3.new(0.95, 6.6, -1.1), 0.45, C.pink)
	part(head, { Size = Vector3.new(0.9, 0.15, 0.15), CFrame = CFrame.new(0, 6.3, -1.42), Color = C.red })
	if look.decorate then
		look.decorate(model, torso, head)
	end
	-- Namensschild über dem Kopf
	iconBillboard(head:FindFirstChild("Face"), look.icon, 2.6)
	return model
end

builders.MascotSunny = function()
	return buildMascot("MascotSunny", {
		body = C.yellow, belly = C.cream, head = C.yellow, leg = C.orange, shoe = C.red, glove = C.white, icon = "🌞",
		decorate = function(_, torso, head)
			-- Sonnenstrahlen rund um den Kopf
			for i = 0, 9 do
				local a = i / 10 * math.pi * 2
				local ray = part(head, { Class = "WedgePart", Size = Vector3.new(0.4, 0.9, 0.7), Color = C.orange })
				ray.CFrame = CFrame.new(0, 6.9, 0.2) * CFrame.Angles(0, 0, a) * CFrame.new(0, 1.9, 0)
			end
			-- Latzhose
			part(torso, { Size = Vector3.new(2.6, 1.2, 0.3), CFrame = CFrame.new(0, 2.8, -1.45), Color = C.blue })
		end,
	})
end

builders.MascotBruno = function()
	return buildMascot("MascotBruno", {
		body = C.brown, belly = C.wood, head = C.brown, leg = C.brown, shoe = C.dark, glove = C.wood, icon = "🐻",
		decorate = function(_, torso, head)
			for _, x in ipairs({ -1.1, 1.1 }) do
				ball(head, Vector3.new(x, 8.2, 0), 1, C.brown)
				ball(head, Vector3.new(x, 8.2, -0.25), 0.55, C.wood)
			end
			ball(head, Vector3.new(0, 6.55, -1.25), 1.1, C.wood) -- Schnauze
			ball(head, Vector3.new(0, 6.75, -1.75), 0.4, C.black) -- Nase
			-- rote Fliege
			for _, x in ipairs({ -0.35, 0.35 }) do
				local w = part(torso, { Class = "WedgePart", Size = Vector3.new(0.2, 0.6, 0.5), Color = C.red })
				w.CFrame = CFrame.new(x, 5.1, -1.2) * CFrame.Angles(0, (x < 0) and math.pi / 2 or -math.pi / 2, 0)
			end
			ball(torso, Vector3.new(0, 5.1, -1.3), 0.35, C.red)
		end,
	})
end

builders.MascotCloudy = function()
	local skyBlue = Color3.fromRGB(170, 215, 255)
	return buildMascot("MascotCloudy", {
		body = C.white, belly = skyBlue, head = Color3.fromRGB(235, 240, 255), leg = C.dark, shoe = C.dark, glove = C.white, icon = "☁️",
		decorate = function(_, torso, head)
			-- Wolken-Wolle
			for i = 0, 7 do
				local a = i / 8 * math.pi * 2
				ball(torso, Vector3.new(math.cos(a) * 1.4, 3.8 + math.sin(a * 2) * 0.3, math.sin(a) * 1.2), 1.4, C.white)
			end
			for i = 0, 4 do
				ball(head, Vector3.new(-0.9 + i * 0.45, 8.3 + (i % 2) * 0.25, 0.1), 1.1, C.white)
			end
			-- Schlappohren
			for _, x in ipairs({ -1.5, 1.5 }) do
				local ear = part(head, { Size = Vector3.new(0.4, 1.1, 0.5), Color = C.dark })
				ear.CFrame = CFrame.new(x, 7.4, 0) * CFrame.Angles(0, 0, (x < 0) and math.rad(40) or math.rad(-40))
			end
			-- Regenbogen-Schal
			for i, color in ipairs({ C.red, C.yellow, C.lime, C.blue }) do
				cylinder(torso, CFrame.new(0, 5.3 - i * 0.12, 0), 2.6 - i * 0.05, 0.12, color)
			end
		end,
	})
end

function ModelFactory.Build(itemId)
	local builder = builders[itemId]
	if not builder then
		warn("[ModelFactory] Kein Modell für", itemId)
		local model = newModel(itemId)
		return model
	end
	local model = builder()
	local def = Catalog.Get(itemId)
	if def and def.overPath then
		-- Möbel auf Wegen sollen Gäste nicht blockieren
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide = false
			end
		end
	end
	local scale = DECO_SCALE[itemId]
	if scale then
		local base = model.PrimaryPart
		local size = base.Size
		local cf = base.CFrame
		model:ScaleTo(scale)
		base.Size = size
		base.CFrame = cf
	end
	-- Detaillierte Blender-Modelle drüberlegen, sobald sie hochgeladen sind (sonst bleibt der Platzhalter)
	MeshLibrary.Dress(model, itemId)
	return model
end

-- Baustellen-Modell mit Absperrung und Countdown-Schild
function ModelFactory.BuildConstruction(itemId)
	local model, w, d = newModel(itemId)
	model.Name = itemId .. "_Construction"
	local item = Catalog.Get(itemId)
	part(model, {
		Size = Vector3.new(w - 0.4, 0.2, d - 0.4),
		CFrame = CFrame.new(0, 0.1, 0),
		Color = Color3.fromRGB(190, 160, 120),
		Material = Enum.Material.Sand,
	})
	if item.category ~= "path" then
		local hw, hd = w / 2 - 0.4, d / 2 - 0.4
		local corners = { { -hw, -hd }, { hw, -hd }, { hw, hd }, { -hw, hd } }
		for i = 1, 4 do
			local a = corners[i]
			local b = corners[(i % 4) + 1]
			local pa = Vector3.new(a[1], 0, a[2])
			local pb = Vector3.new(b[1], 0, b[2])
			part(model, { Size = Vector3.new(0.4, 2.2, 0.4), CFrame = CFrame.new(pa + Vector3.new(0, 1.1, 0)), Color = C.white })
			beam(model, pa + Vector3.new(0, 1.6, 0), pb + Vector3.new(0, 1.6, 0), 0.4, (i % 2 == 0) and C.orange or C.white)
		end
		if w * d >= 16 * 16 then
			-- Kran für große Baustellen
			local h = math.min(30, 8 + w * 0.4)
			part(model, { Size = Vector3.new(1, h, 1), CFrame = CFrame.new(-hw + 1.5, h / 2, -hd + 1.5), Color = C.yellow })
			part(model, { Size = Vector3.new(1, 1, w * 0.6), CFrame = CFrame.new(-hw + 1.5, h, -hd + 1.5 + w * 0.3 - 0.5), Color = C.yellow })
		end
	end
	local signPart = part(model, {
		Name = "SignAnchor",
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.new(0, (item.category == "path") and 2 or 4, 0),
		Transparency = 1,
		CanCollide = false,
	})
	local bb = Instance.new("BillboardGui")
	bb.Name = "ConstructionSign"
	bb.Size = UDim2.new(0, 160, 0, 56)
	bb.MaxDistance = (item.category == "path") and 40 or 150
	bb.LightInfluence = 0
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.BackgroundColor3 = C.orange
	frame.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -10, 1, -6)
	label.Position = UDim2.new(0, 5, 0, 3)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = C.white
	label.Text = "🚧 " .. item.icon
	label.Parent = frame
	bb.Parent = signPart
	return model
end

return ModelFactory
