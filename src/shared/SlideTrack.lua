--[[
	Rutschen: Form der Bahnen (gemeinsam für Modell und Fahrt).
	Alle Angaben relativ zur Mitte des Modells (Base), +Z = unten/vorne.
	- GiantSlide: 5 gerade Wellenbahnen
	- WaterSlide: 2 geschlängelte Röhren-Bahnen, enden im Becken
]]

local SlideTrack = {}

SlideTrack.Configs = {
	GiantSlide = { lanes = 5, width = 4, topY = 20, zTop = -17, zBottom = 19, seconds = 6, shape = "waves" },
	WaterSlide = { lanes = 2, width = 6, topY = 18, zTop = -15, zBottom = 11, seconds = 7, shape = "curvy", poolZ = 15.5, poolY = 0.9 },
}

-- Werte der Riesenrutsche (ältere Aufrufe ohne Typ)
local G = SlideTrack.Configs.GiantSlide
SlideTrack.LANES = G.lanes
SlideTrack.LANE_WIDTH = G.width
SlideTrack.TOP_Y = G.topY
SlideTrack.Z_TOP = G.zTop
SlideTrack.Z_BOTTOM = G.zBottom
SlideTrack.SLIDE_SECONDS = G.seconds

function SlideTrack.Config(kind)
	return SlideTrack.Configs[kind or "GiantSlide"] or G
end

function SlideTrack.LaneX(lane, kind)
	local c = SlideTrack.Config(kind)
	return (lane - (c.lanes + 1) / 2) * c.width
end

-- Punkt auf der Bahn (u = 0 oben, 1 unten)
function SlideTrack.Point(lane, u, kind)
	local c = SlideTrack.Config(kind)
	u = math.clamp(u, 0, 1)
	local z = c.zTop + (c.zBottom - c.zTop) * u
	local x = SlideTrack.LaneX(lane, kind)
	local y
	if c.shape == "curvy" then
		-- Verspielte Kurven: beide Bahnen schwingen GLEICH (parallel), so kreuzen sie sich nie.
		-- Start und Auslauf gerade (Plattform / Becken), dazwischen 2,5 Bögen.
		local env = math.clamp(u / 0.12, 0, 1) * math.clamp((1 - u) / 0.15, 0, 1)
		x = x + math.sin((u - 0.12) / 0.73 * math.pi * 2.5) * 2.4 * env
		y = 1.6 + (c.topY - 1.6) * (1 - u) ^ 1.3
		return Vector3.new(x, math.max(1.6, y), z)
	end
	if c.shape == "snake" then
		-- Schlangenlinien, gleichmäßig fallend, flacher Auslauf ins Becken
		local side = (lane == 1) and 1 or -1
		x = x + math.sin(u * math.pi * 3) * 2.2 * side * math.clamp((1 - u) * 1.5, 0, 1)
		y = 1.6 + (c.topY - 1.6) * (1 - u) ^ 1.3
		return Vector3.new(x, math.max(1.6, y), z)
	end
	-- steiler Start, dann Wellen, flacher Auslauf
	local drop = (1 - u) ^ 1.6
	local waves = math.sin(u * math.pi * 5) * 0.9 * math.clamp(u / 0.2, 0, 1) * (1 - u)
	y = 1.2 + (c.topY - 1.2) * drop + waves
	return Vector3.new(x, math.max(1.2, y), z)
end

-- Lage auf der Bahn (Blick bergab)
function SlideTrack.CFrameAt(lane, u, kind)
	local a = SlideTrack.Point(lane, u, kind)
	local b = SlideTrack.Point(lane, math.min(1, u + 0.01), kind)
	if u >= 0.99 then
		b = a + Vector3.new(0, 0, 1)
	end
	return CFrame.lookAt(a, b)
end

function SlideTrack.Seconds(kind)
	return SlideTrack.Config(kind).seconds
end

-- Fahrtverlauf: langsam anschieben, schnell werden, unten ausrollen
function SlideTrack.Progress(t, kind)
	local x = math.clamp(t / SlideTrack.Seconds(kind), 0, 1)
	return x * x * (3 - 2 * x) * 0.35 + x * 0.65
end

return SlideTrack
