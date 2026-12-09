--[[
	Grundstücksformen (Standard, Groß, Riesig) und Umrechnung von Parks zwischen ihnen.

	Jede Form hat ein eigenes Raster (w x d Felder). Darin liegt der 40x40-Kern
	(= das Standard-Grundstück) an der Position core, mit dem Eingang mittig vorne.
	Gespeicherte Bauteile haben Feld-Koordinaten im Raster der Form, auf der der Park zuletzt stand
	(profile.plotTier). Beim Umzug werden sie über den Kern verschoben: Alles bleibt an derselben
	Stelle relativ zum Eingang. Was auf der neuen Fläche keinen Platz hat, kommt ins Lager.

	Die Formen selbst kommen aus WorldLayout (erzeugt von tools/world/build_layout.py).
]]

local Config = require(script.Parent.Config)
local Catalog = require(script.Parent.Catalog)
local WorldLayout = require(script.Parent.WorldLayout)

local PlotShapes = {}

PlotShapes.Order = { "S", "L", "XL" }
local RANK = { S = 1, L = 2, XL = 3 }

local cache = {}
local buildCache = {}

local function key(x, z)
	return x * 1000 + z
end

local function pointInPoly(px, pz, poly)
	local inside = false
	local n = #poly
	local j = n
	for i = 1, n do
		local xi, zi = poly[i][1], poly[i][2]
		local xj, zj = poly[j][1], poly[j][2]
		if (zi > pz) ~= (zj > pz) then
			local xc = xi + (pz - zi) * (xj - xi) / (zj - zi)
			if px < xc then
				inside = not inside
			end
		end
		j = i
	end
	return inside
end

-- Gültige Stufe ("" oder unbekannt = Standard)
function PlotShapes.Normalize(tier)
	if RANK[tier] then
		return tier
	end
	return "S"
end

function PlotShapes.Rank(tier)
	return RANK[PlotShapes.Normalize(tier)]
end

-- Form mit Maske (Menge der bebaubaren Felder), Eingang, Eingangsfeldern und Startwegen
function PlotShapes.Get(tier)
	tier = PlotShapes.Normalize(tier)
	if cache[tier] then
		return cache[tier]
	end
	local def = WorldLayout.Shapes[tier]
	local mask = {}
	local count = 0
	local e = 0.02
	for x = 0, def.w - 1 do
		for z = 0, def.d - 1 do
			if pointInPoly(x + e, z + e, def.outline)
				and pointInPoly(x + 1 - e, z + e, def.outline)
				and pointInPoly(x + e, z + 1 - e, def.outline)
				and pointInPoly(x + 1 - e, z + 1 - e, def.outline)
			then
				mask[key(x, z)] = true
				count = count + 1
			end
		end
	end
	local cx, cz = def.core[1], def.core[2]
	local en = Config.ENTRANCE
	local entryCells = {}
	for _, c in ipairs(Config.ENTRY_CELLS) do
		table.insert(entryCells, { c[1] + cx, c[2] + cz })
	end
	local shape = {
		tier = tier,
		w = def.w,
		d = def.d,
		core = { cx, cz },
		outline = def.outline,
		mask = mask,
		cells = count,
		entrance = { x = en.x + cx, z = en.z + cz, w = en.w, d = en.d },
		entryCells = entryCells,
	}
	cache[tier] = shape
	return shape
end

-- Bebaubare Fläche, wenn jemand mit kleinerer Stufe vorübergehend auf einem größeren Grundstück steht:
-- nur der Teil seiner eigenen Form (am Kern ausgerichtet). Sonst die ganze Form.
function PlotShapes.ForPlot(plotTier, buildTier)
	plotTier = PlotShapes.Normalize(plotTier)
	buildTier = PlotShapes.Normalize(buildTier or plotTier)
	if RANK[buildTier] >= RANK[plotTier] then
		return PlotShapes.Get(plotTier)
	end
	local id = plotTier .. ">" .. buildTier
	if buildCache[id] then
		return buildCache[id]
	end
	local big = PlotShapes.Get(plotTier)
	local small = PlotShapes.Get(buildTier)
	local dx, dz = big.core[1] - small.core[1], big.core[2] - small.core[2]
	local mask = {}
	local count = 0
	for k in pairs(small.mask) do
		local x, z = math.floor(k / 1000), k % 1000
		local nk = key(x + dx, z + dz)
		if big.mask[nk] then
			mask[nk] = true
			count = count + 1
		end
	end
	local shape = table.clone(big)
	shape.mask = mask
	shape.cells = count
	shape.restricted = buildTier
	buildCache[id] = shape
	return shape
end

function PlotShapes.Contains(shape, x, z)
	return shape.mask[key(x, z)] == true
end

-- Liegt die Fläche komplett auf bebaubaren Feldern?
function PlotShapes.AreaInside(shape, x, z, w, d)
	if x < 0 or z < 0 or x + w > shape.w or z + d > shape.d then
		return false
	end
	local mask = shape.mask
	for ix = x, x + w - 1 do
		for iz = z, z + d - 1 do
			if not mask[key(ix, iz)] then
				return false
			end
		end
	end
	return true
end

function PlotShapes.HitsEntrance(shape, x, z, w, d)
	local e = shape.entrance
	return x < e.x + e.w and x + w > e.x and z < e.z + e.d and z + d > e.z
end

-- Verschiebung der Feld-Koordinaten von einer Form in eine andere (über den Kern)
function PlotShapes.Delta(fromTier, toTier)
	local a = PlotShapes.Get(fromTier)
	local b = PlotShapes.Get(toTier)
	return b.core[1] - a.core[1], b.core[2] - a.core[2]
end

local function footprint(item)
	local def = Catalog.Get(item.id)
	if not def then
		return nil
	end
	local w, d = def.size[1], def.size[2]
	if (item.r or 0) % 2 == 1 then
		return d, w
	end
	return w, d
end

--[[
	Park in eine andere Form umrechnen.
	items: Liste gespeicherter Bauteile (Koordinaten im Raster von fromTier)
	stash: Liste Bauteile im Lager (Koordinaten relativ zum Kern)
	target: Form (PlotShapes.Get / ForPlot) des neuen Grundstücks
	Rückgabe: neue items (im Raster von target), neues Lager, Anzahl ins Lager gelegt, Anzahl zurückgeholt
	Bauteile behalten ihre uid. Die Eingabelisten werden nicht verändert (Tabellen werden kopiert).
]]
function PlotShapes.Convert(items, stash, fromTier, target)
	local from = PlotShapes.Get(fromTier)
	local dx, dz = target.core[1] - from.core[1], target.core[2] - from.core[2]
	local kept, newStash = {}, {}
	local stored, restored = 0, 0
	local occupied = {} -- Ebene -> Feld -> true (Wege/Wasser, Brücken, Möbel dürfen übereinander)

	local function fits(item, x, z)
		local w, d = footprint(item)
		if not w then
			return false
		end
		if not PlotShapes.AreaInside(target, x, z, w, d) then
			return false
		end
		if PlotShapes.HitsEntrance(target, x, z, w, d) then
			return false
		end
		local layer = Catalog.Layer(item.id)
		local used = occupied[layer]
		if used then
			for ix = x, x + w - 1 do
				for iz = z, z + d - 1 do
					if used[key(ix, iz)] then
						return false
					end
				end
			end
		end
		return true
	end

	local function occupy(item, x, z)
		local w, d = footprint(item)
		local layer = Catalog.Layer(item.id)
		occupied[layer] = occupied[layer] or {}
		for ix = x, x + w - 1 do
			for iz = z, z + d - 1 do
				occupied[layer][key(ix, iz)] = true
			end
		end
	end

	for _, item in ipairs(items) do
		local copy = table.clone(item)
		copy.x = item.x + dx
		copy.z = item.z + dz
		if fits(copy, copy.x, copy.z) then
			occupy(copy, copy.x, copy.z)
			table.insert(kept, copy)
		else
			-- ins Lager: Koordinaten relativ zum Kern
			copy.x = item.x - from.core[1]
			copy.z = item.z - from.core[2]
			table.insert(newStash, copy)
			stored = stored + 1
		end
	end
	-- Lager: zurückholen, was jetzt passt (frühere Einlagerungen)
	local remaining = {}
	for _, item in ipairs(stash or {}) do
		local copy = table.clone(item)
		local x, z = item.x + target.core[1], item.z + target.core[2]
		if fits(copy, x, z) then
			copy.x, copy.z = x, z
			occupy(copy, x, z)
			table.insert(kept, copy)
			restored = restored + 1
		else
			table.insert(remaining, copy)
		end
	end
	for _, item in ipairs(newStash) do
		table.insert(remaining, item)
	end
	return kept, remaining, stored, restored
end

-- Bebaubare Felder zu möglichst wenigen Rechtecken zusammenfassen (Boden, Karte)
-- Rückgabe: Liste { x1, x2, z1, z2 } (x2/z2 exklusiv)
function PlotShapes.Rects(shape)
	local rects = {}
	local open = {} -- "x1:x2" -> Rechteck, das in der vorigen Reihe endete
	for z = 0, shape.d - 1 do
		local runs = {}
		local x = 0
		while x < shape.w do
			if shape.mask[x * 1000 + z] then
				local x1 = x
				while x < shape.w and shape.mask[x * 1000 + z] do
					x = x + 1
				end
				table.insert(runs, { x1, x })
			else
				x = x + 1
			end
		end
		local nextOpen = {}
		for _, run in ipairs(runs) do
			local k = run[1] .. ":" .. run[2]
			local r = open[k]
			if r then
				r.z2 = z + 1
			else
				r = { x1 = run[1], x2 = run[2], z1 = z, z2 = z + 1 }
				table.insert(rects, r)
			end
			nextOpen[k] = r
		end
		open = nextOpen
	end
	return rects
end

-- Startwege eines neuen Parks (im Raster der Form)
function PlotShapes.StarterPaths(tier)
	local s = PlotShapes.Get(tier)
	local list = {}
	for _, c in ipairs(Config.STARTER_PATHS) do
		table.insert(list, { c[1] + s.core[1], c[2] + s.core[2] })
	end
	return list
end

return PlotShapes
