--[[
	Müll & Wohlfühl-Skala
	- Gäste (NPCs und Spieler) haben nach dem Essen/Trinken Müll in der Hand.
	  Ist ein Mülleimer in der Nähe, landet er dort, sonst irgendwann auf dem Weg.
	- Müll auf dem Boden stört Gäste (weniger glücklich -> mehr 😞) und senkt die Parkbewertung.
	- Spieler können Müll aufheben (+Coins), ein Hausmeister-Häuschen räumt automatisch auf.
	- Wohlfühl-Wert (0-100) pro Park: Müll, Toiletten und Mülleimer. Steht als Attribut am Park-Modell.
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

-- Wohlfühl-Wert berechnen und am Park speichern
function LitterService.Wellbeing(plot)
	local hasAttraction, toilets, bins = false, 0, 0
	for _, entry in pairs(plot.items) do
		if entry.complete then
			local def = Catalog.Get(entry.data.id)
			if def.category == "ride" or def.category == "stall" then
				hasAttraction = true
			end
			if def.need == "toilet" then
				toilets = toilets + 1
			end
			if def.tags and def.tags.bin then
				bins = bins + 1
			end
		end
	end
	local value = 100 - #listOf(plot) * Config.LITTER_WELLBEING
	if hasAttraction and toilets == 0 then
		value = value - 20
	end
	if hasAttraction and bins == 0 then
		value = value - 15
	end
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
	if LitterService.BinNear(plot, cx, cz) then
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
	-- Hausmeister-Häuschen räumen regelmäßig auf
	task.spawn(function()
		while true do
			task.wait(Config.JANITOR_INTERVAL)
			for _, plot in ipairs(Services.PlotService.Plots) do
				local list = litter[plot]
				if list and #list > 0 then
					local janitors = 0
					for _, entry in pairs(plot.items) do
						local def = entry.complete and Catalog.Get(entry.data.id)
						if def and def.tags and def.tags.janitor then
							janitors = janitors + 1
						end
					end
					for _ = 1, math.min(janitors * 2, #list) do
						local piece = list[1]
						if piece then
							removePiece(plot, piece, false)
						end
					end
					if janitors > 0 then
						LitterService.Update(plot)
					end
				end
			end
		end
	end)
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
