--[[
	Rasterhilfen. Jedes Grundstück hat ein eigenes Koordinatensystem (Plot-CFrame im Mittelpunkt,
	lokale +Z-Achse zeigt zum zentralen Platz). Felder x/z laufen von 0 bis GRID-1.
	Gespeichert werden nur lokale Felder, daher kann ein Park auf jedes freie Grundstück geladen werden.
	Größere Grundstücke (PlotShapes) haben ein größeres Raster; Feld (0,0) liegt immer bei
	plotCFrame * (-HALF, 0, -HALF), das Plot-CFrame ist also ein "virtueller" Mittelpunkt.
]]

local Config = require(script.Parent.Config)
local Catalog = require(script.Parent.Catalog)
local PlotShapes = require(script.Parent.PlotShapes)

local GridUtil = {}

local CELL = Config.CELL
local HALF = Config.GRID * Config.CELL / 2

-- Größe eines Elements unter Berücksichtigung der Drehung (0..3, je 90 Grad)
function GridUtil.Footprint(itemId, rot)
	local item = Catalog.Get(itemId)
	local w, d = item.size[1], item.size[2]
	if rot % 2 == 1 then
		return d, w
	end
	return w, d
end

-- Lokaler Mittelpunkt einer Fläche (Ankerfeld = kleinste x/z-Ecke)
function GridUtil.AreaCenter(x, z, w, d)
	return Vector3.new((x + w / 2) * CELL - HALF, 0, (z + d / 2) * CELL - HALF)
end

function GridUtil.CellCenter(x, z)
	return Vector3.new((x + 0.5) * CELL - HALF, 0, (z + 0.5) * CELL - HALF)
end

function GridUtil.ItemCFrame(plotCFrame, itemId, x, z, rot)
	local w, d = GridUtil.Footprint(itemId, rot)
	local center = GridUtil.AreaCenter(x, z, w, d)
	return plotCFrame * CFrame.new(center) * CFrame.Angles(0, rot * math.pi / 2, 0)
end

function GridUtil.CellWorld(plotCFrame, x, z)
	return plotCFrame * GridUtil.CellCenter(x, z)
end

-- Weltposition -> Feld (kann außerhalb liegen)
function GridUtil.WorldToCell(plotCFrame, worldPos)
	local p = plotCFrame:PointToObjectSpace(worldPos)
	return math.floor((p.X + HALF) / CELL), math.floor((p.Z + HALF) / CELL)
end

-- Weltposition -> Ankerfeld für ein Element, das mittig auf dem Zeiger liegen soll
function GridUtil.WorldToAnchor(plotCFrame, worldPos, w, d)
	local p = plotCFrame:PointToObjectSpace(worldPos)
	local fx = (p.X + HALF) / CELL - w / 2
	local fz = (p.Z + HALF) / CELL - d / 2
	return math.floor(fx + 0.5), math.floor(fz + 0.5)
end

-- shape (optional, aus PlotShapes): Form des Grundstücks. Ohne Form gilt das Standard-Quadrat.
function GridUtil.InBounds(x, z, w, d, shape)
	if shape then
		return PlotShapes.AreaInside(shape, x, z, w, d)
	end
	return x >= 0 and z >= 0 and x + w <= Config.GRID and z + d <= Config.GRID
end

function GridUtil.Key(x, z)
	return x * 1000 + z
end

function GridUtil.KeyToCell(key)
	return math.floor(key / 1000), key % 1000
end

-- Überschneidet sich die Fläche mit dem Eingangsportal?
function GridUtil.HitsEntrance(x, z, w, d, shape)
	local e = shape and shape.entrance or Config.ENTRANCE
	return x < e.x + e.w and x + w > e.x and z < e.z + e.d and z + d > e.z
end

-- Alle Felder einer Fläche
function GridUtil.Cells(x, z, w, d)
	local list = {}
	for ix = x, x + w - 1 do
		for iz = z, z + d - 1 do
			table.insert(list, { ix, iz })
		end
	end
	return list
end

-- Felder direkt neben einer Fläche (4er-Nachbarschaft)
function GridUtil.Neighbors(x, z, w, d)
	local list = {}
	for ix = x, x + w - 1 do
		table.insert(list, { ix, z - 1 })
		table.insert(list, { ix, z + d })
	end
	for iz = z, z + d - 1 do
		table.insert(list, { x - 1, iz })
		table.insert(list, { x + w, iz })
	end
	return list
end

-- Prüft, ob eine Fläche frei ist. occupied ist eine Tabelle key -> uid.
-- allowOccupant(uid) darf belegte Felder erlauben (z. B. Brücke über Wasser).
-- shape (optional): Form des Grundstücks (PlotShapes), sonst Standard-Quadrat.
function GridUtil.IsFree(occupied, x, z, w, d, ignoreUid, allowOccupant, shape)
	if not GridUtil.InBounds(x, z, w, d, shape) then
		return false
	end
	if GridUtil.HitsEntrance(x, z, w, d, shape) then
		return false
	end
	for ix = x, x + w - 1 do
		for iz = z, z + d - 1 do
			local owner = occupied[GridUtil.Key(ix, iz)]
			if owner ~= nil and owner ~= ignoreUid and not (allowOccupant and allowOccupant(owner)) then
				return false
			end
		end
	end
	return true
end

return GridUtil
