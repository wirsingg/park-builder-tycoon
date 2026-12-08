--[[
	Streckenverlauf der Holzachterbahn (lokale Koordinaten relativ zur Modellmitte).
	Catmull-Rom-Spline durch Kontrollpunkte, als geschlossene Schleife.
	Wird von ModelFactory (Schienen bauen) und RideService (Zug bewegen) gemeinsam genutzt.
]]

local CoasterTrack = {}

local POINTS = {
	Vector3.new(-18, 2, 14), -- 1 Station Anfang
	Vector3.new(-6, 2, 14), -- 2 Station Mitte
	Vector3.new(6, 2, 14), -- 3 Station Ende / Liftbeginn
	Vector3.new(16, 8, 13), -- 4 Lifthill
	Vector3.new(22, 18, 9), -- 5 Lifthill oben
	Vector3.new(24, 21, 0), -- 6 Kuppe
	Vector3.new(19, 6, -10), -- 7 erste Abfahrt
	Vector3.new(8, 2.5, -15), -- 8 Tal
	Vector3.new(-4, 11, -15), -- 9 Kamelbuckel
	Vector3.new(-14, 4, -14), -- 10
	Vector3.new(-23, 8, -5), -- 11 Steilkurve
	Vector3.new(-24, 4, 6), -- 12
}

local SUBDIVISIONS = 8
local LIFT_SEGMENTS = { [3] = true, [4] = true, [5] = true }
local STATION_SEGMENTS = { [1] = true, [2] = true }

local cache = nil

local function catmull(p0, p1, p2, p3, t)
	local t2 = t * t
	local t3 = t2 * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

function CoasterTrack.Get()
	if cache then
		return cache
	end
	local n = #POINTS
	local samples = {}
	for i = 1, n do
		local p0 = POINTS[((i - 2) % n) + 1]
		local p1 = POINTS[i]
		local p2 = POINTS[(i % n) + 1]
		local p3 = POINTS[((i + 1) % n) + 1]
		for s = 0, SUBDIVISIONS - 1 do
			local t = s / SUBDIVISIONS
			table.insert(samples, {
				pos = catmull(p0, p1, p2, p3, t),
				lift = LIFT_SEGMENTS[i] == true,
				station = STATION_SEGMENTS[i] == true,
			})
		end
	end
	-- Kumulierte Länge
	local total = 0
	for i = 1, #samples do
		samples[i].dist = total
		local nextSample = samples[(i % #samples) + 1]
		total = total + (nextSample.pos - samples[i].pos).Magnitude
	end
	local maxY = 0
	for _, s in ipairs(samples) do
		maxY = math.max(maxY, s.pos.Y)
	end
	cache = {
		samples = samples,
		length = total,
		maxY = maxY,
		-- Startpunkt des Zuges: Kontrollpunkt 2 (Mitte der Station)
		startDist = samples[SUBDIVISIONS + 1].dist,
	}
	return cache
end

-- Position und Richtung bei Streckenlänge d
function CoasterTrack.At(d)
	local track = CoasterTrack.Get()
	local samples = track.samples
	d = d % track.length
	-- Binäre Suche nach dem Abschnitt
	local lo, hi = 1, #samples
	while lo < hi do
		local mid = math.floor((lo + hi + 1) / 2)
		if samples[mid].dist <= d then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local a = samples[lo]
	local b = samples[(lo % #samples) + 1]
	local segLen = (b.pos - a.pos).Magnitude
	local alpha = 0
	if segLen > 0 then
		alpha = (d - a.dist) / segLen
	end
	local pos = a.pos:Lerp(b.pos, alpha)
	local dir = (b.pos - a.pos)
	if dir.Magnitude < 1e-3 then
		dir = Vector3.new(0, 0, -1)
	end
	return pos, dir.Unit, a
end

-- Geschwindigkeit (Studs/s) an einer Stelle: Lift konstant, sonst Energieerhaltung
function CoasterTrack.Speed(d)
	local track = CoasterTrack.Get()
	local pos, _, sample = CoasterTrack.At(d)
	if sample.lift then
		return 9
	end
	if sample.station then
		return 10
	end
	local drop = math.max(0, track.maxY - pos.Y)
	return 9 + math.sqrt(2 * 32 * drop)
end

return CoasterTrack
