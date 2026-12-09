--[[
	Müll & Wohlfühl-Skala
	- Gäste (NPCs und Spieler) haben nach dem Essen/Trinken Müll in der Hand.
	  Ist ein Mülleimer in der Nähe, landet er dort, sonst irgendwann auf dem Weg.
	- Müll auf dem Boden stört Gäste (weniger glücklich -> mehr 😞) und senkt die Parkbewertung.
	- Spieler können Müll aufheben (+Coins), Hausmeister (JanitorService) laufen herum und räumen auf.
	- Wohlfühl-Wert (0-100) pro Park: Deko, Müll, Toiletten, Mülleimer, Hausmeister. Steht als Attribut am Park-Modell.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local GridUtil = require(Shared.GridUtil)
local Audio = require(Shared.Audio)

local LitterService = {}

local Services
local litter = {} -- [plot] = { {part=, cell=} ... }

local COLORS = {
	Color3.fromRGB(250, 250, 250),
	Color3.fromRGB(239, 71, 76),
	Color3.fromRGB(255, 214, 72),
	Color3.fromRGB(66, 150, 245),
	Color3.fromRGB(150, 220, 90),
}

local function folderOf(plot)
	local f = plot.model:FindFirstChild("Litter")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Litter"
		f.Parent = plot.model
	end
	return f
end

local function listOf(plot)
	litter[plot] = litter[plot] or {}
	return litter[plot]
end

function LitterService.Count(plot)
	return #listOf(plot)
end

-- Mülleimer/Hausmeister im Park (nur fertige)
local function binCells(plot)
	local cells = {}
	for _, entry in pairs(plot.items) do
		if entry.complete then
			local def = Catalog.Get(entry.data.id)
			if def and def.tags and def.tags.bin then
				table.insert(cells, { x = entry.data.x, z = entry.data.z })
			end
		end
	end
	return cells
end

function LitterService.BinNear(plot, cellX, cellZ)
	local r = Config.BIN_REACH_CELLS
	for _, c in ipairs(binCells(plot)) do
		if math.abs(c.x - cellX) <= r and math.abs(c.z - cellZ) <= r then
			return true
		end
	end
	return false
end

-- Alle fertigen Mülleimer (Einträge) im Park
function LitterService.Bins(plot)
	local list = {}
	for _, entry in pairs(plot.items) do
		local def = entry.complete and Catalog.Get(entry.data.id)
		if def and def.tags and def.tags.bin and entry.model then
			table.insert(list, entry)
		end
	end
	return list
end

-- Nächster Mülleimer in Reichweite eines Feldes (oder nil)
function LitterService.NearestBin(plot, cellX, cellZ, reach)
	local best, bestD = nil, math.huge
	for _, entry in ipairs(LitterService.Bins(plot)) do
		local d = math.max(math.abs(entry.data.x - cellX), math.abs(entry.data.z - cellZ))
		if d <= (reach or Config.BIN_REACH_CELLS) and d < bestD then
			best, bestD = entry, d
		end
	end
	return best
end

-- Deckel des Mülleimers kurz aufklappen (Scharnier "Lid.Joint", klappt nach hinten oben)
local opening = {}
function LitterService.OpenBin(model)
	local lid = model and model:FindFirstChild("Lid")
	if not lid or not lid.PrimaryPart or opening[lid] then
		return
	end
	opening[lid] = true
	local rest = lid:GetPivot()
	task.spawn(function()
		local function setAngle(a)
			if lid.Parent then
				lid:PivotTo(rest * CFrame.Angles(-math.rad(a), 0, 0))
			end
		end
		for i = 1, 8 do
			setAngle(100 * i / 8)
			task.wait(0.25 / 8)
		end
		Audio.PlayAt("door_close", lid.PrimaryPart, 0.4)
		task.wait(0.7)
		for i = 7, 0, -1 do
			setAngle(100 * i / 8)
			task.wait(0.3 / 8)
		end
		opening[lid] = nil
	end)
end

-- Für Hausmeister: alle Müllstücke, nächstes freies reservieren, aufheben
function LitterService.List(plot)
	return listOf(plot)
end

function LitterService.ClaimNearest(plot, position, who)
	local best, bestD = nil, math.huge
	local now = os.clock()
	for _, piece in ipairs(listOf(plot)) do
		if (piece.claimedBy == nil or piece.claimedBy == who) and (piece.skipUntil or 0) < now then
			local d = (piece.pos - position).Magnitude
			if d < bestD then
				best, bestD = piece, d
			end
		end
	end
	if best then
		best.claimedBy = who
	end
	return best
end

function LitterService.Release(piece, skipSeconds)
	piece.claimedBy = nil
	if skipSeconds then
		piece.skipUntil = os.clock() + skipSeconds
	end
end

-- Stück vom Boden nehmen: aus der Liste, Teil bleibt bestehen (Hausmeister trägt es)
function LitterService.Take(plot, piece)
	local list = listOf(plot)
	for i, p in ipairs(list) do
		if p == piece then
			table.remove(list, i)
			local prompt = piece.part:FindFirstChild("LitterPrompt")
			if prompt then
				prompt:Destroy()
			end
			LitterService.Update(plot)
			return piece.part.Parent and piece.part or nil
		end
	end
	return nil
end

local function groundAt(plot, position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = { folderOf(plot), plot.guestsFolder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), params)
	return hit and hit.Position or position
end

local function removePiece(plot, piece, byPlayer)
	local list = listOf(plot)
	for i, p in ipairs(list) do
		if p == piece then
			table.remove(list, i)
			break
		end
	end
	if piece.part.Parent then
		if byPlayer then
			Audio.PlayAt("coin", piece.part)
		end
		piece.part:Destroy()
	end
end

-- Müll auf den Boden legen
function LitterService.Drop(plot, position)
	if not plot or plot.ownerUserId == 0 then
		return
	end
	local list = listOf(plot)
	if #list >= Config.LITTER_MAX then
		return
	end
	local ground = groundAt(plot, position)
	local kind = math.random(1, 3)
	local part = Instance.new("Part")
	part.Name = "Litter"
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = COLORS[math.random(1, #COLORS)]
	if kind == 1 then -- zerknülltes Papier
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(0.7, 0.7, 0.7)
	elseif kind == 2 then -- Becher (liegt)
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(0.9, 0.6, 0.6)
	else -- Verpackung
		part.Size = Vector3.new(1, 0.15, 0.7)
	end
	local yaw = math.random() * math.pi * 2
	part.CFrame = CFrame.new(ground + Vector3.new((math.random() - 0.5) * 1.5, part.Size.Y / 2, (math.random() - 0.5) * 1.5)) * CFrame.Angles(0, yaw, 0)
	part.Parent = folderOf(plot)
	local cx, cz = GridUtil.WorldToCell(plot.cframe, ground)
	local piece = { part = part, x = cx, z = cz, pos = part.Position }
	table.insert(list, piece)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LitterPrompt"
	prompt.ActionText = "🧹"
	prompt.ObjectText = "🗑️"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("TextKey", "litter_pick")
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		if not part.Parent then
			return
		end
		removePiece(plot, piece, true)
		Services.EconomyService.AddCoins(player, Config.LITTER_PICK_REWARD)
		Services.EconomyService.Notify(player, "msg_litter_picked", Config.LITTER_PICK_REWARD)
		LitterService.Update(plot)
	end)
	LitterService.Update(plot)
end

-- Müll in der Nähe einer Position (für Gäste)
function LitterService.CountNear(plot, position, radius)
	local n = 0
	for _, piece in ipairs(listOf(plot)) do
		local d = piece.pos - position
		if Vector3.new(d.X, 0, d.Z).Magnitude <= radius then
			n = n + 1
		end
	end
	return n
end

function LitterService.Clear(plot)
	for _, piece in ipairs(listOf(plot)) do
		if piece.part.Parent then
			piece.part:Destroy()
		end
	end
	litter[plot] = {}
	local f = plot.model:FindFirstChild("Litter")
	if f then
		f:ClearAllChildren()
	end
	plot.model:SetAttribute("Litter", 0)
	plot.model:SetAttribute("Wellbeing", 100)
end

-- Wie viele Hausmeister braucht der Park? (wächst mit der Zahl der Wegfelder und Attraktionen)
function LitterService.JanitorsNeeded(plot)
	local paths, attractions = 0, 0
	for _ in pairs(plot.paths or {}) do
		paths = paths + 1
	end
	for _ in pairs(plot.attractions or {}) do
		attractions = attractions + 1
	end
	if attractions == 0 then
		return 0
	end
	return 1 + math.floor(paths / Config.JANITOR_PATH_CELLS)
end

function LitterService.JanitorsHired(plot)
	local n = 0
	for _, entry in pairs(plot.items) do
		local def = entry.complete and Catalog.Get(entry.data.id)
		if def and def.tags and def.tags.janitor then
			n = n + math.clamp(entry.data.staff or 1, 1, Config.JANITORS_PER_HUT)
		end
	end
	return n
end

-- Wohlfühl-Wert berechnen: Grundwert + Deko-Bonus − Müll − Fehlendes. Teilwerte stehen als Attribute am Park.
function LitterService.Wellbeing(plot)
	local attractions, toilets, bins, deco = 0, 0, 0, 0
	for _, entry in pairs(plot.items) do
		if entry.complete then
			local def = Catalog.Get(entry.data.id)
			if def.category == "ride" or def.category == "stall" then
				attractions = attractions + 1
			end
			if def.need == "toilet" then
				toilets = toilets + 1
			end
			if def.tags and def.tags.bin then
				bins = bins + 1
			end
			deco = deco + (Config.DecoPoints[entry.data.id] or 0)
		end
	end
	local paths = 0
	for _ in pairs(plot.paths or {}) do
		paths = paths + 1
	end
	-- Ziel für die Deko wächst mit dem Park
	local target = math.floor(Config.DECO_TARGET_BASE + attractions * Config.DECO_TARGET_PER_ATTRACTION + paths * Config.DECO_TARGET_PER_PATH)
	local decoBonus = math.min(1, deco / math.max(1, target)) * Config.WELLBEING_DECO_MAX
	local value = Config.WELLBEING_BASE + decoBonus - #listOf(plot) * Config.LITTER_WELLBEING
	local hasAttraction = attractions > 0
	if hasAttraction and toilets == 0 then
		value = value - 20
	end
	if hasAttraction and bins == 0 then
		value = value - 15
	end
	local needed = LitterService.JanitorsNeeded(plot)
	local hired = LitterService.JanitorsHired(plot)
	if hired < needed then
		value = value - (needed - hired) * Config.WELLBEING_MISSING_JANITOR
	end
	plot.model:SetAttribute("WbDeco", math.floor(deco))
	plot.model:SetAttribute("WbDecoTarget", target)
	plot.model:SetAttribute("WbJanitors", hired)
	plot.model:SetAttribute("WbJanitorsNeeded", needed)
	plot.model:SetAttribute("WbToilets", toilets)
	plot.model:SetAttribute("WbBins", bins)
	return math.clamp(math.floor(value), 0, 100)
end

function LitterService.Update(plot)
	local wellbeing = LitterService.Wellbeing(plot)
	local count = #listOf(plot)
	local changed = plot.model:GetAttribute("Wellbeing") ~= wellbeing or plot.model:GetAttribute("Litter") ~= count
	plot.model:SetAttribute("Wellbeing", wellbeing)
	plot.model:SetAttribute("Litter", count)
	if changed then
		-- Bewertung neu (Müll zieht ab)
		plot.rating = Services.PlotService.ComputeRating(plot)
		plot.model:SetAttribute("Rating", plot.rating)
		if plot.ownerPlayer and plot.ownerPlayer.Parent then
			Services.EconomyService.MarkDirty(plot.ownerPlayer)
		end
	end
end

-- Spieler hat aufgegessen: in den Eimer, wenn einer in der Nähe ist, sonst auf den Boden
function LitterService.PlayerFinished(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local plot = Services.PlotService.GetPlotAt(root.Position)
	if not plot then
		return
	end
	local cx, cz = GridUtil.WorldToCell(plot.cframe, root.Position)
	local bin = LitterService.NearestBin(plot, cx, cz)
	if bin then
		LitterService.OpenBin(bin.model)
		Services.EconomyService.Notify(player, "msg_trash_bin")
		return
	end
	LitterService.Drop(plot, root.Position)
	Services.EconomyService.Notify(player, "msg_trash_dropped")
end

function LitterService.Init(services)
	Services = services
end

function LitterService.Start()
	-- Aufräumen erledigen jetzt echte Hausmeister (JanitorService)
	-- Wohlfühl-Wert regelmäßig auffrischen (z. B. nach Bauen/Abreißen)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, plot in ipairs(Services.PlotService.Plots) do
				if plot.ownerUserId ~= 0 then
					LitterService.Update(plot)
				end
			end
		end
	end)
end

return LitterService
