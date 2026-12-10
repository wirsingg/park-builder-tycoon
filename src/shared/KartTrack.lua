--[[
	Kartbahn (Special, 20 x 16 Felder = 80 x 64 Studs, alles mit SCALE 1.25 gegenüber dem ersten Entwurf): Streckenverlauf und Hilfsfunktionen.
	Koordinaten sind lokal zum Modell (Mitte der Grundfläche, Boden y = 0, Front -Z).
	Die Mittellinie ist eine geschlossene Catmull-Rom-Kurve durch CONTROL.
	Eingang, Tuning-Kiosk und Start/Ziel liegen alle vorne (-Z). Strecke ist um SHIFT nach +Z verschoben,
	damit vor der Startgeraden ein Streifen für Eingang und Kiosk frei bleibt.
	Start/Ziel liegt am ersten Punkt (0, -17 * SCALE + 3) auf der unteren Geraden, gefahren wird in +X-Richtung
	(gegen den Uhrzeigersinn von oben gesehen).
]]

local KartTrack = {}

local SCALE = 1.25
KartTrack.SCALE = SCALE
KartTrack.SIZE = Vector3.new(80, 0, 64) -- Grundfläche in Studs (20 x 16 Felder)
local SHIFT = Vector3.new(0, 0, 3) -- Strecke + Innenfeld nach hinten, vorne bleibt Platz für Eingang/Kiosk
KartTrack.SHIFT = SHIFT
KartTrack.WIDTH = 10 * SCALE -- Fahrbahnbreite (12.5)
KartTrack.BARRIER_GAP = 0.6 -- Abstand Fahrbahnrand -> Bande
KartTrack.SURFACE_Y = 0.35 -- Oberkante Asphalt

KartTrack.CONTROL = {
	Vector3.new(0 * SCALE, 0, -17 * SCALE) + SHIFT,
	Vector3.new(16 * SCALE, 0, -17 * SCALE) + SHIFT,
	Vector3.new(23 * SCALE, 0, -15 * SCALE) + SHIFT,
	Vector3.new(26 * SCALE, 0, -8 * SCALE) + SHIFT,
	Vector3.new(26 * SCALE, 0, 2 * SCALE) + SHIFT,
	Vector3.new(23 * SCALE, 0, 10 * SCALE) + SHIFT,
	Vector3.new(16 * SCALE, 0, 15 * SCALE) + SHIFT,
	Vector3.new(8 * SCALE, 0, 17 * SCALE) + SHIFT,
	Vector3.new(0 * SCALE, 0, 14 * SCALE) + SHIFT,
	Vector3.new(-6 * SCALE, 0, 9 * SCALE) + SHIFT,
	Vector3.new(-12 * SCALE, 0, 12 * SCALE) + SHIFT,
	Vector3.new(-18 * SCALE, 0, 17 * SCALE) + SHIFT,
	Vector3.new(-24 * SCALE, 0, 13 * SCALE) + SHIFT,
	Vector3.new(-26 * SCALE, 0, 4 * SCALE) + SHIFT,
	Vector3.new(-26 * SCALE, 0, -8 * SCALE) + SHIFT,
	Vector3.new(-23 * SCALE, 0, -15 * SCALE) + SHIFT,
	Vector3.new(-16 * SCALE, 0, -17 * SCALE) + SHIFT,
}

-- Objekte im Innenfeld (lokale Koordinaten)
KartTrack.TUNING_SHOP = Vector3.new(-12, 0, -8) * SCALE + SHIFT
KartTrack.PIT_GARAGE = { minX = -20 * SCALE, maxX = -4 * SCALE, minZ = -10 * SCALE + 3, maxZ = -5 * SCALE + 3 }
KartTrack.GRANDSTAND = { minX = 4 * SCALE, maxX = 20 * SCALE, minZ = -10 * SCALE + 3, maxZ = -3 * SCALE + 3, rows = 3, perRow = 6 }
-- Bestzeiten-Würfel auf einem Mast im Innenfeld, von allen 4 Seiten lesbar
KartTrack.LEADERBOARD = Vector3.new(12 * SCALE, 14, 2 * SCALE + 3) -- Mitte des Würfels
KartTrack.LEADERBOARD_SIZE = 7 -- Kantenlänge des Würfels
-- Vorne vor der Startgeraden (außerhalb der Bande): Eingangsschild rechts, Tuning-Kiosk links der Startbrücke
KartTrack.ENTRANCE = Vector3.new(6, 0, -29)
KartTrack.TUNING_KIOSK = Vector3.new(-6, 0, -29)

-- Alle Maße der Bauteile wachsen mit (PROP = SCALE). ModelFactory, KartService, KartController
-- und das Blender-Mesh (tools/blender/kart.py) lesen nur von hier.
local PROP = SCALE
KartTrack.PROP = PROP
KartTrack.DIM = {
	-- Kart (lokal zum Chassis, Front -Z)
	KART_W = 3.2 * PROP, -- 4.0
	KART_L = 5 * PROP, -- 6.25
	KART_H = 0.5 * PROP, -- Chassis-Dicke
	WHEEL_X = 1.6 * PROP, -- ±2.0
	WHEEL_Z_FRONT = -1.7 * PROP, -- -2.125
	WHEEL_Z_REAR = 1.8 * PROP, -- 2.25
	WHEEL_Y = 0.3 * PROP, -- Radmitte über Chassismitte
	WHEEL_R = 0.55 * PROP, -- Reifenradius (unterkante = Chassis-Unterkante)
	WHEEL_W = 0.7 * PROP, -- Reifenbreite
	SEAT_Y = 0.6 * PROP,
	SEAT_Z = 0.5 * PROP,
	-- Chassis-Mitte über dem Asphalt
	KART_RIDE = 0.5 * PROP / 2 + 0.03,
	-- Banden
	BARRIER_H = 1.6 * PROP, -- 2.0
	BARRIER_T = 0.8 * PROP, -- 1.0
	-- Start/Ziel-Brücke
	GANTRY_POST_X = KartTrack.WIDTH / 2 + 1.4 * PROP, -- W/2 + 1.75
	GANTRY_H = 7 * PROP, -- 8.75
	GANTRY_BAR_Y = 6.6 * PROP, -- 8.25
	-- Boxengarage
	GARAGE_H = 4.6 * PROP, -- 5.75
	-- Tribüne
	STAND_ROW_D = 2.2 * PROP, -- 2.75
	STAND_STEP0 = 0.6 * PROP, -- 0.75
	STAND_STEP = 1.1 * PROP, -- ~1.4
	STAND_ROOF_Y = 6.8 * PROP, -- 8.5
	-- Tuning-Kiosk am Eingang
	KIOSK_W = 2.4 * PROP, -- 3.0
	KIOSK_H = 2.6 * PROP, -- 3.25
	KIOSK_D = 1.4 * PROP,
	-- gepflasterter Vorplatz: vom Vorderrand (z = -SIZE.Z/2) bis hier
	PLAZA_Z = -25.6, -- Außenkante der vorderen Bande
}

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
		local pos, dir = KartTrack.At(slot[1] * SCALE)
		local p = pos + KartTrack.Normal(dir) * slot[2] * SCALE + Vector3.new(0, KartTrack.SURFACE_Y, 0)
		KartTrack.GRID[i] = CFrame.lookAt(p, p + dir)
	end
end

return KartTrack
