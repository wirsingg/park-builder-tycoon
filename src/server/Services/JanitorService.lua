--[[
	Hausmeister
	- Jedes fertige Hausmeister-Häuschen hat 1 bis 3 Hausmeister (entry.data.staff, im Häuschen einstellen).
	- Ein Hausmeister läuft über die Wege zum nächsten Müll, hebt ihn auf (trägt bis zu 3 Stück)
	  und bringt ihn zum nächsten Mülleimer – der Deckel klappt dabei auf.
	- Gibt es keinen Mülleimer, bringt er den Müll zum Häuschen.
	- Ohne Müll schlendert er mit dem Besen in der Nähe seines Häuschens herum.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local GridUtil = require(Shared.GridUtil)

local JanitorService = {}

local Services
local janitors = {} -- [plot] = { [key] = janitor }

local function isJanitorHut(entry)
	local def = entry.complete and Catalog.Get(entry.data.id)
	return def and def.tags and def.tags.janitor
end

local function cellPos(plot, key)
	local x, z = GridUtil.KeyToCell(key)
	return GridUtil.CellWorld(plot.cframe, x, z) + Vector3.new(0, 1, 0)
end

-- Wegfelder um ein Bauteil (bzw. das Feld selbst, wenn es ein Weg ist)
local function accessKeys(plot, x, z, w, d)
	local keys = {}
	for ix = x, x + w - 1 do
		for iz = z, z + d - 1 do
			local k = GridUtil.Key(ix, iz)
			if plot.paths[k] then
				table.insert(keys, k)
			end
		end
	end
	for _, cell in ipairs(GridUtil.Neighbors(x, z, w, d)) do
		local k = GridUtil.Key(cell[1], cell[2])
		if plot.paths[k] then
			table.insert(keys, k)
		end
	end
	return keys
end

local function hutKeys(plot, entry)
	local d = entry.data
	local w, dd = GridUtil.Footprint(d.id, d.r)
	return accessKeys(plot, d.x, d.z, w, dd)
end

local function alive(j)
	return j.alive and j.model.Parent ~= nil and j.humanoid.Health > 0
end

local function moveTo(j, position, timeout)
	local root = j.model.PrimaryPart
	if not root then
		return false
	end
	j.humanoid:MoveTo(position)
	local start = os.clock()
	while os.clock() - start < timeout do
		if not alive(j) then
			return false
		end
		local flat = Vector3.new(root.Position.X - position.X, 0, root.Position.Z - position.Z)
		if flat.Magnitude < 1.6 then
			return true
		end
		task.wait(0.15)
	end
	-- hängt fest: kleines Stück teleportieren
	j.model:PivotTo(CFrame.new(position + Vector3.new(0, 2, 0)))
	return true
end

local function walkPath(plot, j, path)
	for i = 2, #path do
		if not alive(j) or not plot.paths[path[i]] then
			return false
		end
		moveTo(j, cellPos(plot, path[i]), 4)
		j.cell = path[i]
	end
	return true
end

-- Müll an die rechte Hand hängen
local function carry(j, part)
	local hand = j.model:FindFirstChild("RightHand") or j.model:FindFirstChild("Right Arm") or j.model.PrimaryPart
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	part.CFrame = hand.CFrame * CFrame.new(0, -0.6 - #j.carried * 0.3, -0.2)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = part
	weld.Parent = part
	part.Parent = j.model
	table.insert(j.carried, part)
end

local function dumpCarried(j)
	for _, part in ipairs(j.carried) do
		part:Destroy()
	end
	j.carried = {}
end

local function goToBin(plot, j)
	local Litter = Services.LitterService
	local root = j.model.PrimaryPart
	local best, bestPath = nil, nil
	-- nächsten erreichbaren Mülleimer suchen (nach Luftlinie sortiert, max. 4 Versuche)
	local bins = Litter.Bins(plot)
	table.sort(bins, function(a, b)
		local pa = a.model:GetPivot().Position
		local pb = b.model:GetPivot().Position
		return (pa - root.Position).Magnitude < (pb - root.Position).Magnitude
	end)
	for i = 1, math.min(4, #bins) do
		local keys = accessKeys(plot, bins[i].data.x, bins[i].data.z, 1, 1)
		local path = #keys > 0 and Services.PlotService.FindPath(plot, j.cell, keys)
		if path then
			best, bestPath = bins[i], path
			break
		end
	end
	if best then
		walkPath(plot, j, bestPath)
		if not alive(j) then
			return
		end
		local binPos = best.model:GetPivot().Position
		local away = Vector3.new(root.Position.X - binPos.X, 0, root.Position.Z - binPos.Z)
		away = (away.Magnitude > 0.1) and away.Unit or Vector3.new(0, 0, 1)
		moveTo(j, binPos + Vector3.new(0, 1, 0) + away * 1.8, 2)
		Litter.OpenBin(best.model)
		task.wait(0.35)
		dumpCarried(j)
		Services.GuestService.Bubble(j.model, "🗑️")
		task.wait(0.6)
		return
	end
	-- kein Mülleimer: zurück zum Häuschen
	local keys = j.hut and j.hut.model and hutKeys(plot, j.hut) or {}
	local path = #keys > 0 and Services.PlotService.FindPath(plot, j.cell, keys)
	if path then
		walkPath(plot, j, path)
	end
	dumpCarried(j)
	Services.GuestService.Bubble(j.model, "🧺")
	task.wait(1)
end

local function wander(plot, j)
	local keys = j.hut and hutKeys(plot, j.hut) or {}
	if #keys == 0 then
		task.wait(3)
		return
	end
	-- zufälliges Wegfeld in der Nähe des Häuschens
	local hx, hz = j.hut.data.x, j.hut.data.z
	local options = {}
	for key in pairs(plot.paths) do
		local x, z = GridUtil.KeyToCell(key)
		if math.abs(x - hx) <= 8 and math.abs(z - hz) <= 8 then
			table.insert(options, key)
		end
	end
	if #options == 0 then
		task.wait(3)
		return
	end
	local target = options[math.random(1, #options)]
	local path = Services.PlotService.FindPath(plot, j.cell, { target })
	if path then
		walkPath(plot, j, path)
	end
	if math.random() < 0.3 then
		Services.GuestService.Bubble(j.model, "🧹")
	end
	task.wait(1.5 + math.random() * 2)
end

local function run(plot, j)
	local Litter = Services.LitterService
	while alive(j) do
		local root = j.model.PrimaryPart
		local piece = (#j.carried < Config.JANITOR_CARRY) and Litter.ClaimNearest(plot, root.Position, j) or nil
		if piece then
			local keys = accessKeys(plot, piece.x, piece.z, 1, 1)
			local path = #keys > 0 and Services.PlotService.FindPath(plot, j.cell, keys)
			if not path then
				Litter.Release(piece, 30) -- nicht erreichbar: später nochmal
				task.wait(0.5)
			else
				walkPath(plot, j, path)
				if alive(j) and piece.part.Parent then
					moveTo(j, piece.pos + Vector3.new(0, 1, 0), 2)
					local part = Litter.Take(plot, piece)
					if part then
						carry(j, part)
						Services.GuestService.Bubble(j.model, "🧹")
						task.wait(0.4)
					end
				end
			end
		elseif #j.carried > 0 then
			goToBin(plot, j)
		else
			wander(plot, j)
		end
		-- Häuschen abgerissen? Dann Feierabend
		if not plot.items[j.hutUid] then
			break
		end
	end
	j.alive = false
	for _, piece in ipairs(Litter.List(plot)) do
		if piece.claimedBy == j then
			piece.claimedBy = nil
		end
	end
	if j.model.Parent then
		j.model:Destroy()
	end
end

local function spawn(plot, entry, key)
	local keys = hutKeys(plot, entry)
	if #keys == 0 then
		return nil -- Häuschen ohne Weg: Hausmeister kommt erst, wenn ein Weg dran ist
	end
	local model, humanoid = Services.GuestService.CreateJanitor()
	local start = keys[math.random(1, #keys)]
	model:PivotTo(CFrame.new(cellPos(plot, start) + Vector3.new(0, 2, 0)))
	model.Parent = plot.guestsFolder
	if model.PrimaryPart then
		pcall(function()
			model.PrimaryPart:SetNetworkOwner(nil)
		end)
	end
	local j = {
		key = key,
		model = model,
		humanoid = humanoid,
		alive = true,
		cell = start,
		hut = entry,
		hutUid = entry.data.uid,
		carried = {},
	}
	task.spawn(function()
		local ok, err = pcall(run, plot, j)
		if not ok then
			warn("[JanitorService] Fehler:", err)
			j.alive = false
			if j.model.Parent then
				j.model:Destroy()
			end
		end
	end)
	return j
end

-- Gewünschte Hausmeister mit den laufenden abgleichen
local function sync(plot)
	local list = janitors[plot] or {}
	janitors[plot] = list
	local wanted = {}
	if plot.ownerUserId ~= 0 then
		for uid, entry in pairs(plot.items) do
			if isJanitorHut(entry) then
				local staff = math.clamp(entry.data.staff or 1, 1, Config.JANITORS_PER_HUT)
				for i = 1, staff do
					wanted[uid .. "#" .. i] = entry
				end
			end
		end
	end
	for key, j in pairs(list) do
		if not wanted[key] or not alive(j) then
			j.alive = false
			if j.model.Parent then
				j.model:Destroy()
			end
			list[key] = nil
		end
	end
	for key, entry in pairs(wanted) do
		if not list[key] then
			list[key] = spawn(plot, entry, key)
		end
	end
end

-- Im Häuschen einen weiteren Hausmeister einstellen
function JanitorService.Hire(player, uid)
	local data = Services.DataService.Get(player)
	local plot = Services.PlotService.GetPlotOfPlayer(player)
	if not data or not plot or plot.isCopy or type(uid) ~= "number" then
		return false
	end
	local entry = plot.items[uid]
	if not entry or not isJanitorHut(entry) then
		return false
	end
	local staff = entry.data.staff or 1
	if staff >= Config.JANITORS_PER_HUT then
		Services.EconomyService.Notify(player, "msg_janitor_full")
		return false
	end
	local cost = Config.JANITOR_HIRE_COST[staff] or Config.JANITOR_HIRE_COST[#Config.JANITOR_HIRE_COST]
	if not Services.EconomyService.TrySpend(player, cost) then
		Services.EconomyService.Notify(player, "msg_not_enough_coins")
		return false
	end
	entry.data.staff = staff + 1
	if entry.model then
		entry.model:SetAttribute("Staff", entry.data.staff)
	end
	Services.EconomyService.MarkDirty(player)
	Services.EconomyService.Notify(player, "msg_janitor_hired", entry.data.staff)
	sync(plot)
	Services.LitterService.Update(plot)
	return true
end

function JanitorService.Init(services)
	Services = services
end

function JanitorService.Start()
	Remotes.Get("HireJanitor").OnServerInvoke = function(player, uid)
		return JanitorService.Hire(player, uid)
	end
	task.spawn(function()
		while true do
			task.wait(3)
			for _, plot in ipairs(Services.PlotService.Plots) do
				local ok, err = pcall(sync, plot)
				if not ok then
					warn("[JanitorService] sync:", err)
				end
			end
		end
	end)
end

return JanitorService
