--[[
	Grundstücke: bauen (Formen aus WorldLayout/PlotShapes, Boden, Metallzaun, Tor, Verkaufsschild),
	Parks laden/entladen (inkl. Umrechnung auf eine andere Grundstücksform),
	Bauteile darstellen, Belegung und Wegenetz für die NPC-Gäste pflegen.
	Die Welt drumherum (Straßen, Platz, Natur) baut WorldService.
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local GridUtil = require(Shared.GridUtil)
local ModelFactory = require(Shared.ModelFactory)
local Audio = require(Shared.Audio)
local SoundConfig = require(Shared.SoundConfig)
local addAmbientSound -- unten definiert
local Localization = require(Shared.Localization)
local WorldLayout = require(Shared.WorldLayout)
local WorldModels = require(Shared.WorldModels)
local PlotShapes = require(Shared.PlotShapes)

local PlotService = {}
PlotService.Plots = {}

local Services -- wird in Init gesetzt (Zugriff auf andere Services)

local function WorldService()
	return Services.WorldService
end

local function formatNum(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (out:gsub("^%.", ""))
end
PlotService.FormatNum = formatNum

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------
local function makePart(parent, props)
	local p = Instance.new("Part")
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		if k ~= "Shape" then
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

---------------------------------------------------------------------------
-- Grundstücke bauen (Form, Boden, Metallzaun, Eingangstor, "Zu verkaufen"-Schild)
---------------------------------------------------------------------------
local TIER_INFO = Config.PlotTiers

local function signedArea(poly)
	local a = 0
	for i = 1, #poly do
		local p, q = poly[i], poly[(i % #poly) + 1]
		a = a + (p[1] * q[2] - q[1] * p[2])
	end
	return a / 2
end

-- Zaunfeld von a nach b (lokale Studs ab Rasterecke), Pfosten am Anfang
local function fenceRun(parent, origin, a, b, withEndPost)
	local dir = b - a
	local length = dir.Magnitude
	if length < 0.5 then
		return
	end
	dir = dir.Unit
	local count = math.max(1, math.floor(length / WorldModels.FENCE_LEN + 0.5))
	local seg = length / count
	for i = 0, count - 1 do
		local s = a + dir * (seg * (i + 0.5))
		local fence = WorldModels.Build("MetalFence")
		WorldModels.StretchX(fence, seg / WorldModels.FENCE_LEN)
		fence:PivotTo(origin * CFrame.fromMatrix(s, dir, Vector3.yAxis))
		fence.Parent = parent
	end
	if withEndPost then
		local post = WorldModels.Build("MetalFencePost")
		post:PivotTo(origin * CFrame.new(b))
		post.Parent = parent
	end
end

local function buildFence(model, plot)
	local shape = plot.fullShape
	local fenceFolder = Instance.new("Model")
	fenceFolder.Name = "Fence"
	fenceFolder.Parent = model
	local poly = shape.outline
	local outward = (signedArea(poly) > 0) and -1 or 1
	local D = shape.d * Config.CELL
	local gate1 = shape.entrance.x * Config.CELL
	local gate2 = (shape.entrance.x + shape.entrance.w) * Config.CELL
	local OFF = 0.4 -- Zaun knapp außerhalb der Baufläche
	for i = 1, #poly do
		local p, q = poly[i], poly[(i % #poly) + 1]
		local a = Vector3.new(p[1] * Config.CELL, 0, p[2] * Config.CELL)
		local b = Vector3.new(q[1] * Config.CELL, 0, q[2] * Config.CELL)
		local dir = (b - a).Unit
		-- Normale (nach außen)
		local n = Vector3.new(-dir.Z, 0, dir.X) * outward
		a = a + n * OFF
		b = b + n * OFF
		local onFront = math.abs(p[2] * Config.CELL - D) < 0.01 and math.abs(q[2] * Config.CELL - D) < 0.01
		if onFront then
			-- Vorderkante: Lücke fürs Eingangstor
			local lo, hi = math.min(a.X, b.X), math.max(a.X, b.X)
			if gate1 < hi and gate2 > lo then
				local g1 = Vector3.new(gate1, 0, a.Z)
				local g2 = Vector3.new(gate2, 0, a.Z)
				if a.X < b.X then
					fenceRun(fenceFolder, plot.origin, a, g1, true)
					fenceRun(fenceFolder, plot.origin, g2, b, false)
					local post = WorldModels.Build("MetalFencePost")
					post:PivotTo(plot.origin * CFrame.new(g2))
					post.Parent = fenceFolder
				else
					fenceRun(fenceFolder, plot.origin, a, g2, true)
					fenceRun(fenceFolder, plot.origin, g1, b, false)
					local post = WorldModels.Build("MetalFencePost")
					post:PivotTo(plot.origin * CFrame.new(g1))
					post.Parent = fenceFolder
				end
			else
				fenceRun(fenceFolder, plot.origin, a, b, false)
			end
		else
			fenceRun(fenceFolder, plot.origin, a, b, false)
		end
	end
end

local function buildFloor(model, plot)
	local shape = plot.fullShape
	local floorModel = Instance.new("Model")
	floorModel.Name = "Floor"
	local CELL = Config.CELL
	local color = Color3.fromRGB(130, 210, 100)
	for _, r in ipairs(PlotShapes.Rects(shape)) do
		local w = (r.x2 - r.x1) * CELL
		local d = (r.z2 - r.z1) * CELL
		makePart(floorModel, {
			Name = "FloorPart",
			Size = Vector3.new(w, 1, d),
			CFrame = plot.origin * CFrame.new(r.x1 * CELL + w / 2, -0.5, r.z1 * CELL + d / 2),
			Color = color,
			Material = Enum.Material.Grass,
		})
	end
	-- Runde Ecken: Scheiben füllen die Rundung bis zum Zaun
	for _, arc in ipairs(WorldLayout.Shapes[plot.tier].arcs) do
		local diameter = arc[3] * 2 * CELL
		makePart(floorModel, {
			Name = "FloorRound",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1, diameter, diameter),
			CFrame = plot.origin * CFrame.new(arc[1] * CELL, -0.501, arc[2] * CELL) * CFrame.Angles(0, 0, math.pi / 2),
			Color = color,
			Material = Enum.Material.Grass,
		})
	end
	floorModel.Parent = model
	return floorModel
end

-- Text auf dem "Zu verkaufen"-Schild
local function forSaleText(plot)
	local info = TIER_INFO[plot.tier]
	local name = Localization.Get("tier_" .. plot.tier, "de")
	if info.coins == 0 then
		return ("🏷️ %s\nFREI · GRATIS"):format(name)
	end
	return ("🏷️ %s\n%s 🪙 / %d R$"):format(name, formatNum(info.coins), info.robux)
end

-- Zustand der Grundstücke für alle Spieler (auch ohne Streaming der Grundstücke selbst)
local statusFolder

local function syncStatus(plot)
	local s = plot.status
	s:SetAttribute("OwnerUserId", plot.ownerUserId)
	s:SetAttribute("OwnerName", plot.ownerName)
	s:SetAttribute("IsCopy", plot.isCopy)
	s:SetAttribute("ParkName", plot.model:GetAttribute("ParkName") or "")
	s:SetAttribute("Rating", plot.rating or 0)
	-- Verkaufsschild nur bei freien Grundstücken
	if plot.sign then
		plot.sign.Parent = (plot.ownerUserId == 0) and plot.model or nil
	end
end
PlotService.SyncStatus = syncStatus

local function buildPlots()
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = workspace

	statusFolder = Instance.new("Folder")
	statusFolder.Name = "PlotStatus"
	statusFolder.Parent = ReplicatedStorage

	local CELL = Config.CELL
	local HALF = Config.GRID * CELL / 2
	for _, layout in ipairs(WorldLayout.Plots) do
		local index = layout.index
		local tier = layout.tier
		local shape = PlotShapes.Get(tier)
		local W, D = shape.w * CELL, shape.d * CELL
		local center = CFrame.new(layout.cx, 0, layout.cz) * CFrame.Angles(0, layout.q * math.pi / 2, 0)
		-- "virtueller" Mittelpunkt: Feld (0,0) liegt bei cframe * (-HALF, 0, -HALF) wie beim Standard-Grundstück
		local cf = center * CFrame.new(HALF - W / 2, 0, HALF - D / 2)
		local origin = cf * CFrame.new(-HALF, 0, -HALF)

		local model = Instance.new("Model")
		model.Name = "Plot" .. index
		local plot = {
			index = index,
			tier = tier,
			fullShape = shape,
			shape = shape,
			model = model,
			cframe = cf,
			origin = origin,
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
		local floorModel = buildFloor(model, plot)
		model.PrimaryPart = floorModel:FindFirstChild("FloorPart")
		buildFence(model, plot)

		local items = Instance.new("Folder")
		items.Name = "Items"
		items.Parent = model
		local guests = Instance.new("Folder")
		guests.Name = "Guests"
		guests.Parent = model
		model:SetAttribute("Index", index)
		model:SetAttribute("Tier", tier)
		model:SetAttribute("BuildTier", tier)
		model:SetAttribute("GridW", shape.w)
		model:SetAttribute("GridD", shape.d)
		model:SetAttribute("GridCFrame", cf)
		model:SetAttribute("OwnerUserId", 0)
		model:SetAttribute("OwnerName", "")
		model:SetAttribute("IsCopy", false)
		model:SetAttribute("Rating", 0)
		model:SetAttribute("GuestCount", 0)
		model.Parent = plotsFolder

		-- Eingangsportal
		local e = shape.entrance
		local entrance = ModelFactory.Build("Entrance")
		entrance:PivotTo(GridUtil.ItemCFrame(cf, "Entrance", e.x, e.z, 0))
		entrance.Parent = model

		local gateX = (e.x + e.w / 2) * CELL
		-- Unsichtbare Sperre im Tor: hält nur Autos auf (Kollisionsgruppe "CarBlocker", siehe CarService)
		pcall(function()
			PhysicsService:RegisterCollisionGroup("CarBlocker")
		end)
		local blocker = Instance.new("Part")
		blocker.Name = "CarBlocker"
		blocker.Size = Vector3.new(e.w * CELL + 4, 10, 1.5)
		blocker.CFrame = origin * CFrame.new(gateX, 5, D + 1)
		blocker.Anchored = true
		blocker.Transparency = 1
		blocker.CanQuery = false
		blocker.CanTouch = false
		blocker.CollisionGroup = "CarBlocker"
		blocker.Parent = model
		-- Gehweg vor dem Tor, Blick ins Grundstück
		local spawnPoint = origin * CFrame.new(gateX, 3.5, D + 3)

		-- "Zu verkaufen"-Schild neben dem Tor auf dem Gehweg
		local sign = WorldModels.Build("ForSaleSign")
		sign:PivotTo(origin * CFrame.new(gateX + 14, 0.45, D + 2.5) * CFrame.Angles(0, math.pi, 0))
		sign:SetAttribute("PlotIndex", index)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PlotPrompt"
		prompt.ActionText = "Ansehen"
		prompt.ObjectText = "Grundstück " .. index
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("PlotIndex", index)
		prompt.Parent = sign.PrimaryPart
		WorldService().SignText(sign, "Board", "", Color3.fromRGB(60, 50, 40))

		local status = Instance.new("Configuration")
		status.Name = "P" .. index
		status:SetAttribute("Index", index)
		status:SetAttribute("Tier", tier)
		status.Parent = statusFolder

		plot.itemsFolder = items
		plot.guestsFolder = guests
		plot.entrance = entrance
		plot.spawnCFrame = spawnPoint
		plot.sign = sign
		plot.status = status
		PlotService.Plots[index] = plot
		WorldService().SignText(sign, "Board", forSaleText(plot), Color3.fromRGB(60, 50, 40))
		syncStatus(plot)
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

---------------------------------------------------------------------------
-- Verbinden: gleiche Bauteile nebeneinander (Blumenbeete, Brücken) werden zu einem großen Element,
-- indem die gemeinsamen Ränder/Geländer ausgeblendet werden.
---------------------------------------------------------------------------
local JOIN_SIDES = {
	FlowerBed = { "EdgeXn", "EdgeXp", "EdgeZn", "EdgeZp" },
	Hedge = { "EdgeXn", "EdgeXp", "EdgeZn", "EdgeZp" },
	BridgeWood = { "RailXn", "RailXp" },
	BridgeStone = { "RailXn", "RailXp" },
}
local SIDE_DIR = {
	EdgeXn = Vector3.new(-1, 0, 0), EdgeXp = Vector3.new(1, 0, 0),
	EdgeZn = Vector3.new(0, 0, -1), EdgeZp = Vector3.new(0, 0, 1),
	RailXn = Vector3.new(-1, 0, 0), RailXp = Vector3.new(1, 0, 0),
}

local function setGroupVisible(group, visible)
	for _, p in ipairs(group:GetDescendants()) do
		if p:IsA("BasePart") then
			if p:GetAttribute("JoinT") == nil then
				p:SetAttribute("JoinT", p.Transparency)
				p:SetAttribute("JoinC", p.CanCollide)
			end
			if visible then
				p.Transparency = p:GetAttribute("JoinT")
				p.CanCollide = p:GetAttribute("JoinC")
			else
				p.Transparency = 1
				p.CanCollide = false
			end
		end
	end
end

local function applyJoins(plot)
	-- Feld -> fertiges, verbindbares Bauteil
	local owners = {}
	for _, entry in pairs(plot.items) do
		local d = entry.data
		if JOIN_SIDES[d.id] and entry.complete then
			local w, dd = GridUtil.Footprint(d.id, d.r)
			for _, cell in ipairs(GridUtil.Cells(d.x, d.z, w, dd)) do
				owners[GridUtil.Key(cell[1], cell[2])] = entry
			end
		end
	end
	for _, entry in pairs(plot.items) do
		local d = entry.data
		local sides = JOIN_SIDES[d.id]
		if sides and entry.complete and entry.model and entry.model.Parent then
			local pivot = entry.model:GetPivot()
			local w, dd = GridUtil.Footprint(d.id, d.r)
			local cells = GridUtil.Cells(d.x, d.z, w, dd)
			for _, side in ipairs(sides) do
				local group = entry.model:FindFirstChild(side)
				if group then
					-- Richtung der Seite im Raster (berücksichtigt die Drehung)
					local dir = plot.cframe:VectorToObjectSpace(pivot:VectorToWorldSpace(SIDE_DIR[side]))
					local dx, dz = math.round(dir.X), math.round(dir.Z)
					local joined = true
					for _, cell in ipairs(cells) do
						local other = owners[GridUtil.Key(cell[1] + dx, cell[2] + dz)]
						if other == nil or other == entry or other.data.id ~= d.id
							or (d.id ~= "FlowerBed" and d.id ~= "Hedge" and (other.data.r % 2) ~= (d.r % 2)) then
							joined = false
							break
						end
					end
					setGroupVisible(group, not joined)
				end
			end
		end
	end
end

-- Belegung, Wege und Zugänge der Attraktionen neu berechnen
function PlotService.Rebuild(plot)
	pcall(applyJoins, plot)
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
	if plot.status then
		plot.status:SetAttribute("Rating", plot.rating)
	end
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

-- Felder direkt hinter dem Eingang (je nach Grundstücksform verschieden)
function PlotService.EntryKeys(plot)
	local keys = {}
	local cells = plot and plot.fullShape and plot.fullShape.entryCells or Config.ENTRY_CELLS
	for _, cell in ipairs(cells) do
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
	model:SetAttribute("Staff", data.staff or 1)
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
		-- Steht auf einem Weg/Brücke/Beet? Dann auf dessen Oberfläche stellen (höchste Fläche gewinnt)
		local lift = 0
		for _, other in ipairs(plot.data.items) do
			local otherDef = Catalog.Get(other.id)
			if other.uid ~= data.uid and otherDef and not otherDef.overPath then
				local w, d = GridUtil.Footprint(other.id, other.r)
				if data.x >= other.x and data.x < other.x + w and data.z >= other.z and data.z < other.z + d then
					local h = 0
					if otherDef.bridge then
						h = 0.7
						if other.id == "BridgeStone" then
							-- Bogenbrücke: Mitte hoch, Rampen halb so hoch
							local mid = (w > d) and (data.x == other.x + 1) or (data.z == other.z + 1)
							h = mid and 1.8 or 1.0
						end
					elseif otherDef.category == "path" then
						h = 0.3
					elseif other.id == "FlowerBed" then
						h = 0.5
					end
					lift = math.max(lift, h)
				end
			end
		end
		cf = cf + Vector3.new(0, lift, 0)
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
-- Freies Grundstück (optional nur einer bestimmten Größe)
function PlotService.FreePlot(tier)
	for _, plot in ipairs(PlotService.Plots) do
		if plot.ownerUserId == 0 and (tier == nil or plot.tier == tier) then
			return plot
		end
	end
	return nil
end

--[[
	Park auf ein Grundstück laden. data.items sind im Raster von data.plotTier gespeichert;
	steht der Park jetzt auf einer anderen Form, werden die Bauteile über den Eingang
	ausgerichtet umgerechnet (was keinen Platz hat, kommt ins Lager data.stash).
	buildTier: höchste Grundstücksgröße, die der Besitzer gekauft hat (kleiner = nur Teilfläche bebaubar).
	Rückgabe: Anzahl eingelagerter und zurückgeholter Bauteile.
]]
function PlotService.LoadPark(plot, userId, name, data, ownerPlayer, isCopy)
	local buildTier = PlotShapes.Normalize(data.maxTier or "S")
	if PlotShapes.Rank(buildTier) > PlotShapes.Rank(plot.tier) then
		buildTier = plot.tier
	end
	plot.shape = PlotShapes.ForPlot(plot.tier, buildTier)
	plot.model:SetAttribute("BuildTier", buildTier)
	local stored, restored = 0, 0
	local fromTier = PlotShapes.Normalize(data.plotTier)
	if fromTier ~= plot.tier or plot.shape.restricted or (type(data.stash) == "table" and #data.stash > 0) then
		local items, stash
		items, stash, stored, restored = PlotShapes.Convert(data.items, data.stash or {}, fromTier, plot.shape)
		if isCopy then
			-- Besuchskopie: gespeicherte Daten nicht verändern
			data = table.clone(data)
		end
		data.items = items
		data.stash = stash
		data.plotTier = plot.tier
	end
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
	syncStatus(plot)
	return stored, restored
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
	syncStatus(plot)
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
	plot.model:SetAttribute("BuildTier", plot.tier)
	plot.shape = plot.fullShape
	setOwnerSign(plot, "PARK")
	syncStatus(plot)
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
	for _, plot in ipairs(PlotService.Plots) do
		local x, z = GridUtil.WorldToCell(plot.cframe, position)
		local shape = plot.fullShape
		if PlotShapes.Contains(shape, x, z) then
			return plot
		end
		-- Gehweg direkt vor dem Tor gehört noch dazu
		if z >= shape.d and z < shape.d + 2 and x >= shape.entrance.x - 1 and x <= shape.entrance.x + shape.entrance.w then
			return plot
		end
	end
	return nil
end

function PlotService.GetPlotByIndex(index)
	return PlotService.Plots[index]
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
	buildPlots()
end

function PlotService.Start() end

return PlotService
