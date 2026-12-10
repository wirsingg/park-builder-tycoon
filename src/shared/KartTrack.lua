--[[
	Kartbahn (Special, 16 x 12 Felder = 64 x 48 Studs): Streckenverlauf und Hilfsfunktionen.
	Koordinaten sind lokal zum Modell (Mitte der Grundfläche, Boden y = 0, Front -Z).
	Die Mittellinie ist eine geschlossene Catmull-Rom-Kurve durch CONTROL.
	Start/Ziel liegt am ersten Punkt (0, -17) auf der unteren Geraden, gefahren wird in +X-Richtung
	(gegen den Uhrzeigersinn von oben gesehen).
]]

local KartTrack = {}

KartTrack.WIDTH = 10 -- Fahrbahnbreite
KartTrack.BARRIER_GAP = 0.6 -- Abstand Fahrbahnrand -> Bande
KartTrack.SURFACE_Y = 0.35 -- Oberkante Asphalt

KartTrack.CONTROL = {
	Vector3.new(0, 0, -17),
	Vector3.new(16, 0, -17),
	Vector3.new(23, 0, -15),
	Vector3.new(26, 0, -8),
	Vector3.new(26, 0, 2),
	Vector3.new(23, 0, 10),
	Vector3.new(16, 0, 15),
	Vector3.new(8, 0, 17),
	Vector3.new(0, 0, 14),
	Vector3.new(-6, 0, 9),
	Vector3.new(-12, 0, 12),
	Vector3.new(-18, 0, 17),
	Vector3.new(-24, 0, 13),
	Vector3.new(-26, 0, 4),
	Vector3.new(-26, 0, -8),
	Vector3.new(-23, 0, -15),
	Vector3.new(-16, 0, -17),
}

-- Objekte im Innenfeld (lokale Koordinaten)
KartTrack.TUNING_SHOP = Vector3.new(-12, 0, -8)
KartTrack.PIT_GARAGE = { minX = -20, maxX = -4, minZ = -10, maxZ = -5 }
KartTrack.GRANDSTAND = { minX = 4, maxX = 20, minZ = -10, maxZ = -3, rows = 3, perRow = 6 }
KartTrack.LEADERBOARD = Vector3.new(12, 5, 2)
KartTrack.ENTRANCE = Vector3.new(29, 0, 21)

local STEPS = 10 -- Unterteilungen je Kurvenstück

local samples -- { {pos, dir, s} }
local length

local function catmull(p0, p1, p2, p3, t)
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

local function build()
	if samples then
		return
	end
	samples = {}
	local n = #KartTrack.CONTROL
	local points = {}
	for i = 1, n do
		local p0 = KartTrack.CONTROL[((i - 2) % n) + 1]
		local p1 = KartTrack.CONTROL[i]
		local p2 = KartTrack.CONTROL[(i % n) + 1]
		local p3 = KartTrack.CONTROL[((i + 1) % n) + 1]
		for k = 0, STEPS - 1 do
			table.insert(points, catmull(p0, p1, p2, p3, k / STEPS))
		end
	end
	local s = 0
	for i, p in ipairs(points) do
		local nextP = points[(i % #points) + 1]
		local d = nextP - p
		table.insert(samples, { pos = p, dir = d.Unit, s = s, len = d.Magnitude })
		s = s + d.Magnitude
	end
	length = s
end

function KartTrack.Samples()
	build()
	return samples
end

function KartTrack.Length()
	build()
	return length
end

-- Position und Fahrtrichtung bei Streckenmeter s (beliebig, wird umgerechnet)
function KartTrack.At(s)
	build()
	s = s % length
	local lo, hi = 1, #samples
	while lo < hi do
		local mid = math.floor((lo + hi + 1) / 2)
		if samples[mid].s <= s then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local a = samples[lo]
	local b = samples[(lo % #samples) + 1]
	local t = (a.len > 0) and ((s - a.s) / a.len) or 0
	local pos = a.pos:Lerp(b.pos, t)
	local dir = (a.dir:Lerp(b.dir, t))
	if dir.Magnitude < 0.01 then
		dir = a.dir
	end
	return pos, dir.Unit
end

-- Nächster Streckenmeter zu einer lokalen Position (für Rundenzählung)
function KartTrack.Progress(localPos)
	build()
	local best, bestD = 0, math.huge
	local flat = Vector3.new(localPos.X, 0, localPos.Z)
	for _, smp in ipairs(samples) do
		local d = (smp.pos - flat).Magnitude
		if d < bestD then
			best, bestD = smp.s, d
		end
	end
	return best, bestD
end

-- rechte Seite (in Fahrtrichtung) = side 1, linke = -1
function KartTrack.Normal(dir)
	return Vector3.new(-dir.Z, 0, dir.X)
end

-- Bandenpunkte (lokal) entlang einer Seite
function KartTrack.BarrierPoints(side)
	build()
	local list = {}
	local offset = KartTrack.WIDTH / 2 + KartTrack.BARRIER_GAP
	for _, smp in ipairs(samples) do
		table.insert(list, smp.pos + KartTrack.Normal(smp.dir) * offset * side)
	end
	return list
end

-- Startaufstellung: 2 Spalten x 3 Reihen hinter der Startlinie, Blick in Fahrtrichtung
KartTrack.GRID = {}
do
	local slots = { { -4, -2.4 }, { -4, 2.4 }, { -10, -2.4 }, { -10, 2.4 }, { -16, -2.4 }, { -16, 2.4 } }
	for i, slot in ipairs(slots) do
		local pos, dir = KartTrack.At(slot[1])
		local p = pos + KartTrack.Normal(dir) * slot[2] + Vector3.new(0, KartTrack.SURFACE_Y, 0)
		KartTrack.GRID[i] = CFrame.lookAt(p, p + dir)
	end
end

return KartTrack
