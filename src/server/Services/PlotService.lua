--[[
	Grundstücke: Welt aufbauen (zentraler Platz + 6 Grundstücke), Parks laden/entladen,
	Bauteile darstellen, Belegung und Wegenetz für die NPC-Gäste pflegen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local GridUtil = require(Shared.GridUtil)
local ModelFactory = require(Shared.ModelFactory)
local Audio = require(Shared.Audio)
local SoundConfig = require(Shared.SoundConfig)
local addAmbientSound -- unten definiert
local Localization = require(Shared.Localization)

local PlotService = {}
PlotService.Plots = {}

local Services -- wird in Init gesetzt (Zugriff auf andere Services)

local PLOT_SIZE = Config.GRID * Config.CELL

---------------------------------------------------------------------------
-- Welt
---------------------------------------------------------------------------
local function makePart(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function setupLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(120, 120, 140)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 165)
	Lighting.GlobalShadows = true
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.25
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

local function plotCFrame(index)
	local perRow = math.ceil(Config.PLOT_COUNT / 2)
	local row = (index <= perRow) and 0 or 1
	local col = (index - 1) % perRow
	local x = (col - (perRow - 1) / 2) * (PLOT_SIZE + Config.PLOT_GAP)
	local z = Config.PLAZA_DEPTH / 2 + PLOT_SIZE / 2
	if row == 0 then
		-- Nördliche Reihe: lokale +Z zeigt zum Platz (Welt +Z)
		return CFrame.new(x, 0, -z)
	end
	-- Südliche Reihe: um 180 Grad gedreht
	return CFrame.new(x, 0, z) * CFrame.Angles(0, math.pi, 0)
end

---------------------------------------------------------------------------
-- Natur: geschmückte Alleen zu jedem Park, Baumreihen zwischen den Grundstücken, Wald außen herum
---------------------------------------------------------------------------
local decoRandom = Random.new(20261209)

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
	if string.sub(itemId, 1, 4) == "Tree" and decoRandom:NextNumber() < 0.2 then
		Audio.SetPlaying(Audio.Loop("loop_birds", model.PrimaryPart), true)
	end
	return model
end

local function randomYaw()
	return CFrame.Angles(0, decoRandom:NextNumber(0, math.pi * 2), 0)
end

local function rock(parent, cf, size)
	makePart(parent, {
		Name = "Rock",
		Size = Vector3.new(size * 1.4, size, size * 1.1),
		CFrame = cf * CFrame.new(0, size * 0.3, 0) * CFrame.Angles(decoRandom:NextNumber(-0.3, 0.3), decoRandom:NextNumber(0, 6), decoRandom:NextNumber(-0.3, 0.3)),
		Color = Color3.fromRGB(150, 150, 160),
	})
end

-- Allee vom Platz zum Parkeingang
local function decorateAvenue(parent, plot)
	local half = PLOT_SIZE / 2
	local e = Config.ENTRANCE
	local walkX = ((e.x + e.w / 2) * Config.CELL) - half
	local length = Config.PLAZA_DEPTH / 2 - 20 -- Mitte des Platzes (Brunnen) bleibt frei
	local cf = plot.cframe
	local walkHalf = e.w * Config.CELL / 2
	for _, side in ipairs({ -1, 1 }) do
		-- Grünstreifen
		makePart(parent, {
			Name = "AvenueGrass",
			Size = Vector3.new(12, 0.2, length),
			CFrame = cf * CFrame.new(walkX + side * (walkHalf + 6.5), 0.08, half + length / 2),
			Color = Color3.fromRGB(110, 195, 90),
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
		-- Große Alleebäume
		local index = 0
		for z = half + 6, half + length - 4, 11 do
			index = index + 1
			local treeId = (index % 2 == 1) and "TreeOak" or "TreeCherry"
			local pos = cf * CFrame.new(walkX + side * (walkHalf + 7), 0, z)
			placeDeco(parent, treeId, pos * randomYaw(), decoRandom:NextNumber(2.2, 2.7))
			-- Blumen zwischen den Bäumen
			placeDeco(parent, "FlowerBed", cf * CFrame.new(walkX + side * (walkHalf + 4), 0, z + 5.5), 1.2)
			-- Hecke am äußeren Rand
			placeDeco(parent, "Hedge", cf * CFrame.new(walkX + side * (walkHalf + 11.5), 0, z + 2.5), 1)
			if decoRandom:NextNumber() < 0.5 then
				rock(parent, cf * CFrame.new(walkX + side * (walkHalf + 10), 0, z + 6), decoRandom:NextNumber(1, 1.8))
			end
		end
		-- Laternen am Wegrand
		for z = half + 12, half + length - 4, 22 do
			placeDeco(parent, "Lamp", cf * CFrame.new(walkX + side * (walkHalf + 1.2), 0, z), 1.3)
		end
		-- Bank in der Mitte der Allee
		local benchCF = cf * CFrame.new(walkX + side * (walkHalf + 2.2), 0, half + length / 2)
			* CFrame.Angles(0, -side * math.pi / 2, 0)
		placeDeco(parent, "Bench", benchCF, 1.2)
	end
	-- Blumenbogen am Anfang der Allee (Platz-Seite)
	local archZ = half + length - 1
	for _, side in ipairs({ -1, 1 }) do
		placeDeco(parent, "Hedge", cf * CFrame.new(walkX + side * (walkHalf + 1), 0, archZ), 1.4)
	end
	makePart(parent, {
		Name = "AvenueArch",
		Size = Vector3.new(walkHalf * 2 + 6, 1.4, 2),
		CFrame = cf * CFrame.new(walkX, 9, archZ),
		Color = Color3.fromRGB(70, 150, 70),
		Material = Enum.Material.Grass,
	})
	for i = -3, 3 do
		local color = ({ ModelFactory.Colors.pink, ModelFactory.Colors.yellow, ModelFactory.Colors.white })[(i + 4) % 3 + 1]
		makePart(parent, {
			Name = "ArchFlower",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.2, 1.2, 1.2),
			CFrame = cf * CFrame.new(walkX + i * 3, 9.8, archZ + 0.6),
			Color = color,
		})
	end
	for _, side in ipairs({ -1, 1 }) do
		makePart(parent, {
			Name = "ArchPost",
			Size = Vector3.new(1, 9, 1),
			CFrame = cf * CFrame.new(walkX + side * (walkHalf + 2.5), 4.5, archZ),
			Color = Color3.fromRGB(70, 150, 70),
			Material = Enum.Material.Grass,
		})
	end
end

local function decorateWorld()
	local parent = Instance.new("Folder")
	parent.Name = "Nature"
	parent.Parent = workspace:FindFirstChild("World") or workspace
	local half = PLOT_SIZE / 2

	for _, plot in ipairs(PlotService.Plots) do
		decorateAvenue(parent, plot)
	end

	-- Baumreihen in den Lücken zwischen den Grundstücken (doppelte Positionen vermeiden)
	local used = {}
	for _, plot in ipairs(PlotService.Plots) do
		for _, side in ipairs({ -1, 1 }) do
			for z = -half + 10, half - 10, 20 do
				local world = plot.cframe * Vector3.new(side * (half + Config.PLOT_GAP / 2), 0, z)
				local key = math.floor(world.X / 4 + 0.5) .. ":" .. math.floor(world.Z / 4 + 0.5)
				if not used[key] then
					used[key] = true
					local id = (decoRandom:NextNumber() < 0.6) and "TreePine" or "TreeOak"
					placeDeco(parent, id, CFrame.new(world) * randomYaw(), decoRandom:NextNumber(2, 2.8))
				end
			end
		end
	end

	-- Wald und Felsen rund um die ganze Anlage
	local perRow = math.ceil(Config.PLOT_COUNT / 2)
	local halfW = (perRow * PLOT_SIZE + (perRow - 1) * Config.PLOT_GAP) / 2
	local halfD = PLOT_SIZE + Config.PLAZA_DEPTH / 2
	local trees = { "TreePine", "TreePine", "TreeOak", "TreeCherry", "TreeOak" }
	for _ = 1, 140 do
		local x, z
		local band = decoRandom:NextNumber(14, 80)
		if decoRandom:NextNumber() < 0.5 then
			x = decoRandom:NextNumber(-halfW - 80, halfW + 80)
			z = (decoRandom:NextNumber() < 0.5) and (-halfD - band) or (halfD + band)
		else
			z = decoRandom:NextNumber(-halfD - 80, halfD + 80)
			x = (decoRandom:NextNumber() < 0.5) and (-halfW - band) or (halfW + band)
		end
		local pos = CFrame.new(x, -0.2, z)
		if decoRandom:NextNumber() < 0.12 then
			rock(parent, pos, decoRandom:NextNumber(2, 5))
		else
			placeDeco(parent, trees[decoRandom:NextInteger(1, #trees)], pos * randomYaw(), decoRandom:NextNumber(2, 3.4))
		end
	end

	-- Blumenring und Kirschbäume um den Brunnen auf dem Platz
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		placeDeco(parent, "FlowerBed", CFrame.new(math.cos(a) * 15, 0, math.sin(a) * 15), 1.3)
	end
	for _, x in ipairs({ -60, 60 }) do
		for _, z in ipairs({ -22, 22 }) do
			placeDeco(parent, "TreeCherry", CFrame.new(x, 0, z) * randomYaw(), 2.4)
			placeDeco(parent, "Bench", CFrame.new(x + 6, 0, z) * CFrame.Angles(0, -math.pi / 2, 0), 1.2)
		end
	end
end

local function buildWorld()
	-- Standard-Baseplate/Spawn aus der Vorlage entfernen
	for _, name in ipairs({ "Baseplate", "SpawnLocation" }) do
		local existing = workspace:FindFirstChild(name)
		if existing and existing:IsA("BasePart") then
			existing:Destroy()
		end
	end

	local world = Instance.new("Folder")
	world.Name = "World"
	world.Parent = workspace

	local perRow = math.ceil(Config.PLOT_COUNT / 2)
	local totalW = perRow * PLOT_SIZE + (perRow - 1) * Config.PLOT_GAP

	makePart(world, {
		Name = "Ground",
		Size = Vector3.new(totalW + 400, 1, 2 * PLOT_SIZE + Config.PLAZA_DEPTH + 400),
		CFrame = CFrame.new(0, -0.7, 0),
		Color = Color3.fromRGB(110, 190, 90),
		Material = Enum.Material.Grass,
	})
	makePart(world, {
		Name = "Plaza",
		Size = Vector3.new(totalW, 1, Config.PLAZA_DEPTH),
		CFrame = CFrame.new(0, -0.5, 0),
		Color = Color3.fromRGB(235, 220, 200),
	})
	-- Bunte Streifen auf dem Platz
	local stripeColors = { ModelFactory.Colors.pink, ModelFactory.Colors.yellow, ModelFactory.Colors.teal }
	for i = -6, 6 do
		makePart(world, {
			Name = "PlazaStripe",
			Size = Vector3.new(6, 0.1, Config.PLAZA_DEPTH - 10),
			CFrame = CFrame.new(i * 40, 0.02, 0),
			Color = stripeColors[(math.abs(i) % 3) + 1],
			CanCollide = false,
		})
	end
	-- Brunnen in der Mitte
	local fountain = ModelFactory.Build("Fountain")
	fountain:ScaleTo(2.5)
	fountain:PivotTo(CFrame.new(0, 0, 0))
	fountain.Parent = world
	Audio.SetPlaying(Audio.Loop("loop_fountain", fountain.PrimaryPart), true)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 0.4, 12)
	spawn.CFrame = CFrame.new(0, 0.2, 30)
	spawn.Color = ModelFactory.Colors.purple
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = world

	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = workspace

	for index = 1, Config.PLOT_COUNT do
		local cf = plotCFrame(index)
		local model = Instance.new("Model")
		model.Name = "Plot" .. index
		local floor = makePart(model, {
			Name = "Floor",
			Size = Vector3.new(PLOT_SIZE, 1, PLOT_SIZE),
			CFrame = cf * CFrame.new(0, -0.5, 0),
			Color = Color3.fromRGB(130, 210, 100),
			Material = Enum.Material.Grass,
		})
		model.PrimaryPart = floor
		-- Bordsteinkante (Eingangsbereich bleibt offen)
		local half = PLOT_SIZE / 2
		local e = Config.ENTRANCE
		local gapStart = e.x * Config.CELL - half
		local gapEnd = (e.x + e.w) * Config.CELL - half
		local curbColor = Color3.fromRGB(240, 235, 225)
		makePart(model, { Name = "Curb", Size = Vector3.new(PLOT_SIZE, 0.8, 1), CFrame = cf * CFrame.new(0, 0.4, -half - 0.5), Color = curbColor })
		makePart(model, { Name = "Curb", Size = Vector3.new(1, 0.8, PLOT_SIZE), CFrame = cf * CFrame.new(-half - 0.5, 0.4, 0), Color = curbColor })
		makePart(model, { Name = "Curb", Size = Vector3.new(1, 0.8, PLOT_SIZE), CFrame = cf * CFrame.new(half + 0.5, 0.4, 0), Color = curbColor })
		local leftLen = gapStart + half
		local rightLen = half - gapEnd
		makePart(model, { Name = "Curb", Size = Vector3.new(leftLen, 0.8, 1), CFrame = cf * CFrame.new(-half + leftLen / 2, 0.4, half + 0.5), Color = curbColor })
		makePart(model, { Name = "Curb", Size = Vector3.new(rightLen, 0.8, 1), CFrame = cf * CFrame.new(half - rightLen / 2, 0.4, half + 0.5), Color = curbColor })
		-- Weg vom Platz zum Eingang
		makePart(model, {
			Name = "EntryWalk",
			Size = Vector3.new(e.w * Config.CELL, 0.3, Config.PLAZA_DEPTH / 2 - 20),
			CFrame = cf * CFrame.new((gapStart + gapEnd) / 2, 0.05, half + (Config.PLAZA_DEPTH / 2 - 20) / 2),
			Color = Color3.fromRGB(205, 190, 175),
			CanCollide = false,
		})
		local items = Instance.new("Folder")
		items.Name = "Items"
		items.Parent = model
		local guests = Instance.new("Folder")
		guests.Name = "Guests"
		guests.Parent = model
		model:SetAttribute("Index", index)
		model:SetAttribute("OwnerUserId", 0)
		model:SetAttribute("OwnerName", "")
		model:SetAttribute("IsCopy", false)
		model:SetAttribute("Rating", 0)
		model:SetAttribute("GuestCount", 0)
		model.Parent = plotsFolder

		-- Eingangsportal
		local entrance = ModelFactory.Build("Entrance")
		entrance:PivotTo(GridUtil.ItemCFrame(cf, "Entrance", e.x, e.z, 0))
		entrance.Parent = model

		local spawnPoint = cf * CFrame.new((gapStart + gapEnd) / 2, 3, half + 10)

		PlotService.Plots[index] = {
			index = index,
			model = model,
			cframe = cf,
			itemsFolder = items,
			guestsFolder = guests,
			entrance = entrance,
			spawnCFrame = spawnPoint, -- Blick ins Grundstück
			ownerUserId = 0,
			ownerName = "",
			ownerPlayer = nil,
			isCopy = false,
			data = nil,
			occupied = {},
			items = {},
			paths = {},
			attractions = {},
			rating = 0,
		}
	end
end

---------------------------------------------------------------------------
-- Bewertung & Wegenetz
---------------------------------------------------------------------------
function PlotService.ComputeRating(plot)
	local rideTypes, rides, stallTypes, deco, benches, bins = {}, 0, {}, 0, 0, 0
	local rideTypeCount, stallTypeCount = 0, 0
	local water, toilets, towers = 0, 0, 0
	for _, entry in pairs(plot.items) do
		if entry.complete then
			local def = Catalog.Get(entry.data.id)
			if def.category == "ride" then
				rides = rides + 1
				if not rideTypes[entry.data.id] then
					rideTypes[entry.data.id] = true
					rideTypeCount = rideTypeCount + 1
				end
			elseif def.need == "toilet" then
				toilets = toilets + 1
			elseif def.need == "view" then
				towers = towers + 1
			elseif def.category == "water" then
				water = water + 1
			elseif def.category == "stall" then
				if not stallTypes[entry.data.id] then
					stallTypes[entry.data.id] = true
					stallTypeCount = stallTypeCount + 1
				end
			elseif def.category == "deco" then
				deco = deco + 1
				if def.tags and def.tags.bench then
					benches = benches + 1
				end
				if def.tags and def.tags.bin then
					bins = bins + 1
				end
			end
		end
	end
	local score = math.min(40, rideTypeCount * 7 + (rides - rideTypeCount) * 2)
		+ math.min(15, stallTypeCount * 5)
		+ math.min(12, deco * 0.4)
		+ math.min(8, benches * 2)
		+ math.min(8, bins * 2)
		+ math.min(7, toilets * 4)
		+ math.min(5, towers * 5)
		+ math.min(5, water * 0.5)
	-- Müll im Park zieht ab
	local dirt = plot.model:GetAttribute("Litter") or 0
	score = score - math.min(25, dirt * 2)
	return math.clamp(math.floor(score), 0, 100)
end

local function isAccessPath(plot, x, z)
	return plot.paths[GridUtil.Key(x, z)] == true
end

-- Belegung, Wege und Zugänge der Attraktionen neu berechnen
function PlotService.Rebuild(plot)
	plot.occupied = {}
	plot.paths = {}
	-- Ebenen: Boden/Wasser, dann Brücken, dann Möbel auf Wegen
	for pass = 1, 3 do
		for uid, entry in pairs(plot.items) do
			local d = entry.data
			if Catalog.Layer(d.id) == pass then
				local w, dd = GridUtil.Footprint(d.id, d.r)
				for _, cell in ipairs(GridUtil.Cells(d.x, d.z, w, dd)) do
					plot.occupied[GridUtil.Key(cell[1], cell[2])] = uid
				end
			end
		end
	end
	for _, entry in pairs(plot.items) do
		local d = entry.data
		local def = Catalog.Get(d.id)
		if def.category == "path" and entry.complete then
			local w, dd = GridUtil.Footprint(d.id, d.r)
			for _, cell in ipairs(GridUtil.Cells(d.x, d.z, w, dd)) do
				plot.paths[GridUtil.Key(cell[1], cell[2])] = true
			end
		end
	end
	plot.attractions = {}
	for uid, entry in pairs(plot.items) do
		local d = entry.data
		local def = Catalog.Get(d.id)
		if entry.complete and (def.category == "ride" or def.category == "stall") then
			local w, dd = GridUtil.Footprint(d.id, d.r)
			local access = {}
			for _, cell in ipairs(GridUtil.Neighbors(d.x, d.z, w, dd)) do
				if isAccessPath(plot, cell[1], cell[2]) then
					table.insert(access, GridUtil.Key(cell[1], cell[2]))
				end
			end
			plot.attractions[uid] = {
				uid = uid,
				id = d.id,
				def = def,
				entry = entry,
				access = access,
			}
		end
	end
	plot.rating = PlotService.ComputeRating(plot)
	plot.model:SetAttribute("Rating", plot.rating)
end

-- Breitensuche über Wegfelder. Liefert Liste von Feld-Keys (inkl. Start und Ziel) oder nil.
function PlotService.FindPath(plot, startKey, targetKeys)
	local targets = {}
	for _, k in ipairs(targetKeys) do
		targets[k] = true
	end
	if targets[startKey] then
		return { startKey }
	end
	local cameFrom = { [startKey] = false }
	local queue = { startKey }
	local head = 1
	while head <= #queue do
		local current = queue[head]
		head = head + 1
		local cx, cz = GridUtil.KeyToCell(current)
		local neighbors = { { cx + 1, cz }, { cx - 1, cz }, { cx, cz + 1 }, { cx, cz - 1 } }
		for _, n in ipairs(neighbors) do
			local nk = GridUtil.Key(n[1], n[2])
			if cameFrom[nk] == nil and plot.paths[nk] then
				cameFrom[nk] = current
				if targets[nk] then
					local path = { nk }
					local step = current
					while step do
						table.insert(path, 1, step)
						step = cameFrom[step]
					end
					return path
				end
				table.insert(queue, nk)
			end
		end
	end
	return nil
end

function PlotService.EntryKeys()
	local keys = {}
	for _, cell in ipairs(Config.ENTRY_CELLS) do
		table.insert(keys, GridUtil.Key(cell[1], cell[2]))
	end
	return keys
end

---------------------------------------------------------------------------
-- Darstellung der Bauteile
---------------------------------------------------------------------------
local function applyAttributes(plot, model, data)
	local w, d = GridUtil.Footprint(data.id, data.r)
	model:SetAttribute("Uid", data.uid)
	model:SetAttribute("ItemId", data.id)
	model:SetAttribute("X", data.x)
	model:SetAttribute("Z", data.z)
	model:SetAttribute("R", data.r)
	model:SetAttribute("W", w)
	model:SetAttribute("D", d)
	model:SetAttribute("FinishAt", data.finishAt or 0)
	model:SetAttribute("Owner", plot.ownerUserId)
	model:SetAttribute("Ticket", data.ticket or -1)
end

-- Dauergeräusche: Baustellenlärm, Wasser, Brunnen, Vögel in Bäumen
local TREES = { TreeOak = true, TreePine = true, TreePalm = true, TreeCherry = true, TreeGiant = true }
addAmbientSound = function(model, data, def, complete)
	local key
	local uid = tonumber(data.uid) or 0
	if not complete then
		if def.category ~= "path" and not def.water and (def.buildTime or 0) >= 6 then
			key = "loop_construction"
		end
	elseif data.id == "Fountain" then
		key = "loop_fountain"
	elseif data.id == "PondSmall" or data.id == "PondLarge" then
		key = "loop_water"
	elseif data.id == "Water" then
		if (uid * 7919) % 100 < SoundConfig.WATER_TILE_CHANCE * 100 then
			key = "loop_water"
		end
	elseif TREES[data.id] then
		if data.id == "TreeGiant" or (uid * 104729) % 100 < SoundConfig.BIRD_CHANCE * 100 then
			key = "loop_birds"
		end
	end
	if key then
		local s = Audio.Loop(key, model.PrimaryPart)
		if s then
			-- versetzt starten, damit nicht alle gleich klingen
			s.PlaybackSpeed = s.PlaybackSpeed * (0.94 + ((uid * 37) % 13) / 100)
			Audio.SetPlaying(s, true)
		end
	end
end

function PlotService.RenderItem(plot, data)
	local existing = plot.items[data.uid]
	if existing and existing.model then
		if existing.ride then
			Services.RideService.Unregister(existing.ride)
			existing.ride = nil
		end
		existing.model:Destroy()
	end
	local now = os.time()
	local complete = (data.finishAt or 0) <= now
	local model
	if complete then
		model = ModelFactory.Build(data.id)
	else
		model = ModelFactory.BuildConstruction(data.id)
		local sign = model:FindFirstChild("ConstructionSign", true)
		if sign then
			sign:SetAttribute("FinishAt", data.finishAt)
			CollectionService:AddTag(sign, "ConstructionSign")
		end
	end
	local cf = GridUtil.ItemCFrame(plot.cframe, data.id, data.x, data.z, data.r)
	if Catalog.Get(data.id).overPath and plot.data then
		-- Steht auf einem Weg? Dann auf die Wegoberfläche stellen
		for _, other in ipairs(plot.data.items) do
			local otherDef = Catalog.Get(other.id)
			if other.uid ~= data.uid and otherDef and otherDef.category == "path" then
				local w, d = GridUtil.Footprint(other.id, other.r)
				if data.x >= other.x and data.x < other.x + w and data.z >= other.z and data.z < other.z + d then
					cf = cf + Vector3.new(0, otherDef.bridge and 0.7 or 0.3, 0)
					break
				end
			end
		end
	end
	model:PivotTo(cf)
	applyAttributes(plot, model, data)
	model.Parent = plot.itemsFolder
	local entry = { data = data, model = model, complete = complete }
	plot.items[data.uid] = entry
	if complete then
		PlotService.ApplyItemName(plot, entry)
	end
	local def = Catalog.Get(data.id)
	addAmbientSound(model, data, def, complete)
	if complete and def.category == "ride" then
		entry.ride = Services.RideService.Register(plot, entry)
	elseif complete and def.category == "stall" then
		Services.StallService.Register(plot, entry)
	end
	return entry
end

function PlotService.RemoveItem(plot, uid)
	local entry = plot.items[uid]
	if not entry then
		return
	end
	if entry.ride then
		Services.RideService.Unregister(entry.ride)
	end
	if entry.model then
		entry.model:Destroy()
	end
	plot.items[uid] = nil
end

local function ownerLang(plot)
	return (plot.data and plot.data.lang) or "de"
end

-- Name auf das Schild eines Fahrgeschäfts/Stands schreiben
function PlotService.ApplyItemName(plot, entry)
	local def = Catalog.Get(entry.data.id)
	if def.category ~= "ride" and def.category ~= "stall" then
		return
	end
	local custom = entry.data.name
	local text = custom or (def.icon .. " " .. Catalog.Name(entry.data.id, ownerLang(plot)))
	entry.model:SetAttribute("CustomName", custom or "")
	for _, gui in ipairs(entry.model:GetDescendants()) do
		if gui:IsA("SurfaceGui") and gui.Name == "NameSign" then
			gui.Label.Text = text
		end
	end
end

local function setOwnerSign(plot, text)
	local arch = plot.entrance:FindFirstChild("Arch")
	if arch then
		for _, gui in ipairs(arch:GetChildren()) do
			if gui:IsA("SurfaceGui") then
				gui.Label.Text = text
			end
		end
	end
end

---------------------------------------------------------------------------
-- Parks laden / entladen
---------------------------------------------------------------------------
function PlotService.FreePlot()
	for _, plot in ipairs(PlotService.Plots) do
		if plot.ownerUserId == 0 then
			return plot
		end
	end
	return nil
end

function PlotService.LoadPark(plot, userId, name, data, ownerPlayer, isCopy)
	plot.ownerUserId = userId
	plot.ownerName = name
	plot.ownerPlayer = ownerPlayer
	plot.isCopy = isCopy
	plot.data = data
	plot.model:SetAttribute("OwnerUserId", userId)
	plot.model:SetAttribute("OwnerName", name)
	plot.model:SetAttribute("IsCopy", isCopy)
	PlotService.RefreshParkName(plot)
	for _, item in ipairs(data.items) do
		PlotService.RenderItem(plot, item)
	end
	PlotService.Rebuild(plot)
	Services.GuestService.StartPlot(plot)
	if Services.MascotService then
		Services.MascotService.StartPlot(plot)
	end
end

function PlotService.ParkName(plot)
	if plot.data and type(plot.data.parkName) == "string" and plot.data.parkName ~= "" then
		return plot.data.parkName
	end
	return Localization.Get("default_park_name", ownerLang(plot), plot.ownerName)
end

function PlotService.RefreshParkName(plot)
	local name = PlotService.ParkName(plot)
	plot.model:SetAttribute("ParkName", name)
	-- Hat der Besitzer selbst einen Namen vergeben? (dann gibt es oben keinen Umbenennen-Knopf mehr)
	plot.model:SetAttribute("CustomName", plot.data ~= nil and type(plot.data.parkName) == "string" and plot.data.parkName ~= "")
	setOwnerSign(plot, name)
end

function PlotService.ClearPlot(plot)
	Services.GuestService.StopPlot(plot)
	if Services.MascotService then
		Services.MascotService.StopPlot(plot)
	end
	Services.LitterService.Clear(plot)
	for uid in pairs(plot.items) do
		PlotService.RemoveItem(plot, uid)
	end
	plot.itemsFolder:ClearAllChildren()
	plot.ownerUserId = 0
	plot.ownerName = ""
	plot.ownerPlayer = nil
	plot.isCopy = false
	plot.data = nil
	plot.items = {}
	plot.occupied = {}
	plot.paths = {}
	plot.attractions = {}
	plot.rating = 0
	plot.model:SetAttribute("OwnerUserId", 0)
	plot.model:SetAttribute("OwnerName", "")
	plot.model:SetAttribute("IsCopy", false)
	plot.model:SetAttribute("ParkName", "")
	plot.model:SetAttribute("CustomName", false)
	plot.model:SetAttribute("Rating", 0)
	plot.model:SetAttribute("GuestCount", 0)
	setOwnerSign(plot, "PARK")
end

function PlotService.GetPlotOfOwner(userId)
	for _, plot in ipairs(PlotService.Plots) do
		if plot.ownerUserId == userId then
			return plot
		end
	end
	return nil
end

function PlotService.GetPlotOfPlayer(player)
	for _, plot in ipairs(PlotService.Plots) do
		if plot.ownerPlayer == player then
			return plot
		end
	end
	return nil
end

-- Auf welchem Grundstück steht diese Position?
function PlotService.GetPlotAt(position)
	local half = PLOT_SIZE / 2
	for _, plot in ipairs(PlotService.Plots) do
		local p = plot.cframe:PointToObjectSpace(position)
		if math.abs(p.X) <= half and math.abs(p.Z) <= half + 6 then
			return plot
		end
	end
	return nil
end

function PlotService.TeleportToPlot(player, plot)
	local character = player.Character
	if character and character.PrimaryPart then
		character:PivotTo(plot.spawnCFrame)
	end
end

---------------------------------------------------------------------------
function PlotService.Init(services)
	Services = services
	setupLighting()
	buildWorld()
	decorateWorld()
end

function PlotService.Start() end

return PlotService
