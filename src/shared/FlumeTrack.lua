--[[
	Wildwasserbahn: Wasserkanal als geschlossene Schleife (gemeinsam für Modell und Fahrt).
	Koordinaten relativ zur Mitte des Modells (Base), Grundfläche 40 x 48 Studs, +Z = vorne.
	Station vorne links, Lifthügel hinten, große Abfahrt auf der rechten Seite mit Platsch vorne rechts.
]]

local FlumeTrack = {}

-- Kontrollpunkte (y = Wasserhöhe)
FlumeTrack.CONTROL = {
	Vector3.new(-12, 1.5, 18), -- Station
	Vector3.new(-15, 1.5, 8),
	Vector3.new(-15, 1.5, -4),
	Vector3.new(-14, 4, -12), -- Lift beginnt
	Vector3.new(-9, 10, -18),
	Vector3.new(0, 13, -19), -- oben
	Vector3.new(9, 13, -18),
	Vector3.new(14, 12.5, -12),
	Vector3.new(15, 11, -6), -- Kante
	Vector3.new(15, 5, 2), -- Abfahrt
	Vector3.new(15, 1.5, 9), -- Platsch
	Vector3.new(12, 1.5, 17),
	Vector3.new(4, 1.5, 20),
	Vector3.new(-5, 1.5, 20),
}
FlumeTrack.SPLASH_INDEX = 11 -- Kontrollpunkt, an dem das Wasser spritzt
FlumeTrack.BOATS = 3
FlumeTrack.BOAT_SPACING = 8 -- Studs zwischen den Booten

local samples, total

local function catmull(p0, p1, p2, p3, t)
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

local function build()
	samples = {}
	local pts = FlumeTrack.CONTROL
	local n = #pts
	local dist = 0
	local prev
	for i = 1, n do
		local p0, p1, p2, p3 = pts[(i - 2) % n + 1], pts[i], pts[i % n + 1], pts[(i + 1) % n + 1]
		for k = 0, 11 do
			local p = catmull(p0, p1, p2, p3, k / 12)
			if prev then
				dist = dist + (p - prev).Magnitude
			end
			table.insert(samples, { pos = p, dist = dist, seg = i })
			prev = p
		end
	end
	total = dist + (samples[1].pos - prev).Magnitude
end

function FlumeTrack.Length()
	if not samples then
		build()
	end
	return total
end

function FlumeTrack.Samples()
	if not samples then
		build()
	end
	return samples
end

-- Position bei Strecke s (läuft im Kreis)
function FlumeTrack.At(s)
	local list = FlumeTrack.Samples()
	s = s % total
	local lo, hi = 1, #list
	while hi - lo > 1 do
		local mid = math.floor((lo + hi) / 2)
		if list[mid].dist <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local a = list[lo]
	local b = list[lo + 1] or { pos = list[1].pos, dist = total }
	local f = (s - a.dist) / math.max(0.001, b.dist - a.dist)
	local pos = a.pos:Lerp(b.pos, f)
	local dir = (b.pos - a.pos)
	if dir.Magnitude < 0.001 then
		dir = Vector3.new(0, 0, -1)
	end
	return pos, dir.Unit, a.seg
end

function FlumeTrack.CFrameAt(s)
	local pos, dir = FlumeTrack.At(s)
	-- Boot bleibt waagerecht quer, neigt sich aber mit dem Gefälle
	return CFrame.lookAt(pos, pos + dir)
end

-- Geschwindigkeit: Station langsam, Lift gemächlich, bergab schnell
function FlumeTrack.Speed(s)
	local _, dir, seg = FlumeTrack.At(s)
	if dir.Y > 0.05 then
		return 5
	elseif dir.Y < -0.1 then
		return 9 + 30 * math.min(1, -dir.Y)
	end
	if seg >= 11 and seg <= 12 then
		return 7 -- nach dem Platsch abbremsen
	end
	return 8
end

return FlumeTrack
