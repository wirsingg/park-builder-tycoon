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
			Size = Vector3.new(e.w * Config.CELL, 0.3, Config.PLAZA_DEPTH / 2 - 4),
			CFrame = cf * CFrame.new((gapStart + gapEnd) / 2, 0.05, half + Config.PLAZA_DEPTH / 4 - 2),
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
	for _, entry in pairs(plot.items) do
		if entry.complete then
			local def = Catalog.Get(entry.data.id)
			if def.category == "ride" then
				rides = rides + 1
				if not rideTypes[entry.data.id] then
					rideTypes[entry.data.id] = true
					rideTypeCount = rideTypeCount + 1
				end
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
	local score = math.min(48, rideTypeCount * 8 + (rides - rideTypeCount) * 2)
		+ math.min(18, stallTypeCount * 6)
		+ math.min(14, deco * 0.4)
		+ math.min(10, benches * 2)
		+ math.min(10, bins * 2.5)
	return math.clamp(math.floor(score), 0, 100)
end

local function isAccessPath(plot, x, z)
	return plot.paths[GridUtil.Key(x, z)] == true
end

-- Belegung, Wege und Zugänge der Attraktionen neu berechnen
function PlotService.Rebuild(plot)
	plot.occupied = {}
	plot.paths = {}
	for uid, entry in pairs(plot.items) do
		local d = entry.data
		local w, dd = GridUtil.Footprint(d.id, d.r)
		for _, cell in ipairs(GridUtil.Cells(d.x, d.z, w, dd)) do
			plot.occupied[GridUtil.Key(cell[1], cell[2])] = uid
		end
		local def = Catalog.Get(d.id)
		if def.category == "path" and entry.complete then
			plot.paths[GridUtil.Key(d.x, d.z)] = true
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
	model:PivotTo(GridUtil.ItemCFrame(plot.cframe, data.id, data.x, data.z, data.r))
	applyAttributes(plot, model, data)
	model.Parent = plot.itemsFolder
	local entry = { data = data, model = model, complete = complete }
	plot.items[data.uid] = entry
	local def = Catalog.Get(data.id)
	if complete and def.category == "ride" then
		entry.ride = Services.RideService.Register(plot, entry)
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
	setOwnerSign(plot, name)
	for _, item in ipairs(data.items) do
		PlotService.RenderItem(plot, item)
	end
	PlotService.Rebuild(plot)
	Services.GuestService.StartPlot(plot)
end

function PlotService.ClearPlot(plot)
	Services.GuestService.StopPlot(plot)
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
end

function PlotService.Start() end

return PlotService
