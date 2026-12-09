--[[
	Riesenrutsche: Form der 5 Bahnen (gemeinsam für Modell und Fahrt).
	Alle Angaben relativ zur Mitte des Modells (Base), +Z = unten/vorne.
]]

local SlideTrack = {}

SlideTrack.LANES = 5
SlideTrack.LANE_WIDTH = 4
SlideTrack.TOP_Y = 20
SlideTrack.Z_TOP = -17
SlideTrack.Z_BOTTOM = 19
SlideTrack.SLIDE_SECONDS = 6

function SlideTrack.LaneX(lane)
	return (lane - (SlideTrack.LANES + 1) / 2) * SlideTrack.LANE_WIDTH
end

-- Punkt auf der Bahn (u = 0 oben, 1 unten)
function SlideTrack.Point(lane, u)
	u = math.clamp(u, 0, 1)
	local z = SlideTrack.Z_TOP + (SlideTrack.Z_BOTTOM - SlideTrack.Z_TOP) * u
	-- steiler Start, dann Wellen, flacher Auslauf
	local drop = (1 - u) ^ 1.6
	local waves = math.sin(u * math.pi * 5) * 0.9 * math.clamp(u / 0.2, 0, 1) * (1 - u)
	local y = 1.2 + (SlideTrack.TOP_Y - 1.2) * drop + waves
	return Vector3.new(SlideTrack.LaneX(lane), math.max(1.2, y), z)
end

-- Lage auf der Bahn (Blick bergab)
function SlideTrack.CFrameAt(lane, u)
	local a = SlideTrack.Point(lane, u)
	local b = SlideTrack.Point(lane, math.min(1, u + 0.01))
	if u >= 0.99 then
		b = a + Vector3.new(0, 0, 1)
	end
	return CFrame.lookAt(a, b)
end

-- Fahrtverlauf: langsam anschieben, schnell werden, unten ausrollen
function SlideTrack.Progress(t)
	local x = math.clamp(t / SlideTrack.SLIDE_SECONDS, 0, 1)
	return x * x * (3 - 2 * x) * 0.35 + x * 0.65
end

return SlideTrack
