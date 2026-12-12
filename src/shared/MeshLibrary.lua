--[[
	Ersetzt die Platzhalter-Optik durch die detaillierten Blender-Modelle (MeshParts mit Texturen).

	Woher die Modelle kommen (in dieser Reihenfolge):
	  1. ReplicatedStorage/ParkModels/<ItemId>  (von Hand importiert, oder vom Server geladen)
	  2. ServerStorage/ParkModels/<ItemId>      (wird beim Start nach ReplicatedStorage verschoben)
	  3. AssetIds.Models[<ItemId>]              (Server lädt per InsertService:LoadAsset)

	Wie es funktioniert:
	  Der Platzhalter wird weiterhin gebaut (Sitze, Drehpunkte, Schilder, Kollision, Türen ...),
	  seine sichtbaren Teile werden aber unsichtbar. Die MeshParts kommen dazu und hängen am
	  richtigen Unter-Modell: Teil "Rotor__fabric_d8343a" -> Unter-Modell "Rotor", "Static__..." -> Modell selbst.
	  Drei Marker-Würfel (_Origin, _AxisX, _AxisZ) aus Blender legen Lage, Drehung und Maßstab fest,
	  egal wie der Roblox-Importer das Modell ausrichtet.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AssetIds = require(script.Parent.AssetIds)

local MeshLibrary = {}

local FOLDER_NAME = "ParkModels"
local MARKER_SPAN = 10 -- Abstand der Achsen-Marker in Blender (Studs)

-- Platzhalter-Teile, die sichtbar bleiben (das Spiel färbt sie um)
local KEEP_VISIBLE = {
	-- Kartbahn: Tafel mit Bestzeiten (SurfaceGui) und Startampel schaltet das Spiel
	Leaderboard = true,
	StartLight1 = true,
	StartLight2 = true,
	StartLight3 = true,
	Door = true,
	Door2 = true,
	-- Bowling: Kugeln, Pins und Anzeigetafel bewegt bzw. beschreibt das Spiel direkt
	BowlingBall = true,
	BowlingPin = true,
	ScoreBoard = true,
}

-- Ersatz-Material, falls der Import keine Texturen mitgebracht hat
local FALLBACK_MATERIAL = {
	paint = Enum.Material.SmoothPlastic,
	metal = Enum.Material.Metal,
	planks = Enum.Material.WoodPlanks,
	planksV = Enum.Material.WoodPlanks,
	wood = Enum.Material.Wood,
	bark = Enum.Material.Wood,
	leaves = Enum.Material.LeafyGrass,
	grass = Enum.Material.Grass,
	stone = Enum.Material.Slate,
	brick = Enum.Material.Brick,
	cobble = Enum.Material.Cobblestone,
	concrete = Enum.Material.Concrete,
	gravel = Enum.Material.Pebble,
	marble = Enum.Material.Marble,
	rooftiles = Enum.Material.Brick,
	shingles = Enum.Material.Slate,
	fabric = Enum.Material.Fabric,
	rubber = Enum.Material.SmoothPlastic,
	soil = Enum.Material.Ground,
	rock = Enum.Material.Rock,
	lavarock = Enum.Material.Basalt,
	water = Enum.Material.Glass,
	sand = Enum.Material.Sand,
	tiles = Enum.Material.CeramicTiles,
	img = Enum.Material.SmoothPlastic,
}

local prepared = {} -- itemId -> { entries = {...} } oder false

-- Each-Meshes für Figuren-Teile (R15): gebaut für diese Teilgröße, beim Anziehen auf die echte Größe skaliert
local EACH_NOMINAL = {
	Head = Vector3.new(1.2, 1.2, 1.2),
	UpperTorso = Vector3.new(2, 1.6, 1),
	LowerTorso = Vector3.new(2, 0.4, 1),
	LeftUpperArm = Vector3.new(1, 1.2, 1),
	RightUpperArm = Vector3.new(1, 1.2, 1),
	LeftLowerArm = Vector3.new(1, 1.05, 1),
	RightLowerArm = Vector3.new(1, 1.05, 1),
	LeftHand = Vector3.new(1, 0.3, 1),
	RightHand = Vector3.new(1, 0.3, 1),
	LeftUpperLeg = Vector3.new(1, 1.2, 1),
	RightUpperLeg = Vector3.new(1, 1.2, 1),
	LeftLowerLeg = Vector3.new(1, 1.2, 1),
	RightLowerLeg = Vector3.new(1, 1.2, 1),
	LeftFoot = Vector3.new(1, 0.3, 1),
	RightFoot = Vector3.new(1, 0.3, 1),
}

local function folder()
	return ReplicatedStorage:FindFirstChild(FOLDER_NAME)
end

local function ensureFolder()
	local f = folder()
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER_NAME
		f.Parent = ReplicatedStorage
	end
	return f
end

local function parseHex(hex)
	if type(hex) ~= "string" or #hex < 6 then
		return nil
	end
	local r = tonumber(hex:sub(1, 2), 16)
	local g = tonumber(hex:sub(3, 4), 16)
	local b = tonumber(hex:sub(5, 6), 16)
	if not (r and g and b) then
		return nil
	end
	return Color3.fromRGB(r, g, b)
end

-- "Rotor__fabric_d8343a__2" -> "Rotor", "fabric", "d8343a"
local function parseName(name)
	local group, rest = name:match("^(.-)__(.+)$")
	if not group then
		return "Static", nil, nil
	end
	rest = rest:gsub("__%d+$", "")
	local kind, color = rest:match("^([%a]+)_(.+)$")
	return group, kind, color
end

local function hasTexture(part)
	if part:FindFirstChildOfClass("SurfaceAppearance") then
		return true
	end
	return part:IsA("MeshPart") and part.TextureID ~= ""
end

local function findMarker(template, name)
	local m = template:FindFirstChild(name, true)
	if m and m:IsA("BasePart") then
		return m
	end
	return nil
end

-- Wandelt das importierte Modell in eine Liste {Teil, Gruppe, relative Lage} um
local function prepare(itemId)
	if prepared[itemId] ~= nil then
		return prepared[itemId]
	end
	local f = folder()
	local template = f and f:FindFirstChild(itemId)
	if not template then
		return nil -- (noch) nicht vorhanden, später erneut versuchen
	end
	local origin = findMarker(template, "_Origin")
	local axisX = findMarker(template, "_AxisX")
	local axisZ = findMarker(template, "_AxisZ")
	local frame, scale
	if origin and axisX and axisZ then
		local vx = axisX.Position - origin.Position
		local vz = axisZ.Position - origin.Position
		scale = MARKER_SPAN / math.max(vx.Magnitude, 1e-4)
		local xAxis = vx.Unit
		local zAxis = vz.Unit
		local yAxis = zAxis:Cross(xAxis).Unit
		frame = CFrame.fromMatrix(origin.Position, xAxis, yAxis, zAxis)
	else
		-- Ohne Marker: Unterkante-Mitte des Modells als Ursprung, keine Drehung
		local cf, size = template:GetBoundingBox()
		frame = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
		scale = 1
	end
	local entries = {}
	for _, d in ipairs(template:GetDescendants()) do
		if d:IsA("BasePart") and d.Name:sub(1, 1) ~= "_" then
			local rel = frame:ToObjectSpace(d.CFrame)
			if math.abs(scale - 1) > 0.001 then
				rel = CFrame.new(rel.Position * scale) * rel.Rotation
			end
			local group, kind, color = parseName(d.Name)
			table.insert(entries, {
				source = d,
				rel = rel,
				size = d.Size * scale,
				group = group,
				kind = kind,
				color = parseHex(color),
			})
		end
	end
	if not (origin and axisX and axisZ) then
		warn(("[MeshLibrary] %s: Marker fehlen, Lage geschätzt"):format(itemId))
	end
	if #entries == 0 then
		warn(("[MeshLibrary] %s: keine Mesh-Teile im Modell gefunden (%d Kinder)"):format(itemId, #template:GetChildren()))
		prepared[itemId] = false
		return false
	end
	prepared[itemId] = { entries = entries }
	return prepared[itemId]
end

function MeshLibrary.Has(itemId)
	local p = prepare(itemId)
	return p ~= nil and p ~= false
end

local function styleMesh(clone, entry)
	clone.Anchored = true
	clone.CanCollide = false
	clone.CanTouch = false
	clone.CanQuery = true
	clone.Massless = true
	clone.CastShadow = true
	local kind = entry.kind
	if kind == "skin" or kind == "tire" or kind == "rim" then
		-- umfärbbare Teile (Kart-Lack/Reifen): ohne Textur, Name wie vom Spiel erwartet
		for _, sa in ipairs(clone:GetChildren()) do
			if sa:IsA("SurfaceAppearance") then
				sa:Destroy()
			end
		end
		if clone:IsA("MeshPart") then
			clone.TextureID = ""
		end
		local names = { skin = "Paint", tire = "Tire", rim = "Rim" }
		local attrs = { skin = "KartSkin", tire = "KartTire", rim = "KartRim" }
		clone.Material = (kind == "rim") and Enum.Material.Metal or ((kind == "tire") and Enum.Material.Fabric or Enum.Material.SmoothPlastic)
		clone.Name = names[kind]
		clone:SetAttribute(attrs[kind], true)
		if entry.color then
			clone.Color = entry.color
		end
		return
	end
	if kind == "neon" then
		for _, sa in ipairs(clone:GetChildren()) do
			if sa:IsA("SurfaceAppearance") then
				sa:Destroy()
			end
		end
		if clone:IsA("MeshPart") then
			clone.TextureID = ""
		end
		clone.Material = Enum.Material.Neon
		if entry.color then
			clone.Color = entry.color
		end
		clone.CastShadow = false
	elseif kind == "glass" then
		clone.Material = Enum.Material.Glass
		clone.Transparency = 0.55
		if entry.color then
			clone.Color = entry.color
		end
		clone.CastShadow = false
	elseif kind == "water" then
		clone.Transparency = 0.12
		clone.CastShadow = false
		if not hasTexture(clone) then
			clone.Material = Enum.Material.Glass
			clone.Color = entry.color or Color3.fromRGB(63, 167, 224)
		end
	elseif not hasTexture(clone) then
		clone.Material = FALLBACK_MATERIAL[kind or ""] or Enum.Material.SmoothPlastic
		if entry.color then
			clone.Color = entry.color
		end
	end
end

-- Hängt die Meshes an ein frisch gebautes Platzhalter-Modell (noch am Ursprung).
-- Gibt true zurück, wenn das Modell jetzt die detaillierte Optik hat.
function MeshLibrary.Dress(model, itemId)
	local p = prepare(itemId)
	if not p then
		return false
	end
	local base = model.PrimaryPart
	if not base then
		return false
	end
	-- Ursprung des Modells: Mitte der Grundfläche auf Bodenhöhe (Base liegt 0.1 höher)
	local originCF = base.CFrame * CFrame.new(0, -base.Size.Y / 2, 0)

	-- "Each<Name>"-Gruppen: Mesh wird an JEDES Teil mit diesem Namen geschweißt (z. B. Bowling-Pins)
	local eachGroups = {}
	for _, entry in ipairs(p.entries) do
		local target = entry.group:match("^Each(.+)$")
		if target then
			eachGroups[target] = eachGroups[target] or {}
			table.insert(eachGroups[target], entry)
		end
	end

	-- Platzhalter-Optik ausblenden (Funktion bleibt: Sitze, Kollision, Schilder, Lichter)
	local proxies = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= base and d.Name ~= "Pivot" then
			if eachGroups[d.Name] then
				table.insert(proxies, d)
			end
			if not KEEP_VISIBLE[d.Name] or eachGroups[d.Name] then
				d.Transparency = 1
				d.CastShadow = false
			end
		end
	end

	for _, proxy in ipairs(proxies) do
		-- Lage beim Bau merken: Mesh steht aufrecht wie im Modell, egal wie das Teil gedreht ist
		local offset = proxy.CFrame:Inverse() * CFrame.new(proxy.Position) * originCF.Rotation
		for _, entry in ipairs(eachGroups[proxy.Name]) do
			local clone = entry.source:Clone()
			for _, child in ipairs(clone:GetChildren()) do
				if not child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
			local nominal = EACH_NOMINAL[proxy.Name]
			if nominal then
				local k = proxy.Size / nominal
				clone.Size = entry.size * k
				clone.CFrame = proxy.CFrame * offset * (CFrame.new(entry.rel.Position * k) * entry.rel.Rotation)
			else
				clone.Size = entry.size
				clone.CFrame = proxy.CFrame * offset * entry.rel
			end
			styleMesh(clone, entry)
			clone.Anchored = false
			clone.Massless = true
			clone.CanQuery = false
			clone:SetAttribute("BaseTransparency", clone.Transparency)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = proxy
			weld.Part1 = clone
			weld.Parent = clone
			clone.Parent = proxy
		end
		proxy:SetAttribute("MeshProxy", true)
		if proxy.Name == "Head" then
			-- Figur mit Mesh-Kopf: Gesicht ist im Mesh
			for _, dec in ipairs(proxy:GetChildren()) do
				if dec:IsA("Decal") then
					dec:Destroy()
				end
			end
		end
	end

	local normal = {}
	for _, entry in ipairs(p.entries) do
		if not entry.group:match("^Each") then
			table.insert(normal, entry)
		end
	end
	for _, entry in ipairs(normal) do
		local clone = entry.source:Clone()
		for _, child in ipairs(clone:GetChildren()) do
			if not child:IsA("SurfaceAppearance") then
				child:Destroy()
			end
		end
		clone.Size = entry.size
		clone.CFrame = originCF * entry.rel
		styleMesh(clone, entry)
		local parent = model
		if entry.group ~= "Static" then
			parent = model:FindFirstChild(entry.group) or model
		end
		clone.Parent = parent
		-- Physik-Wagen (Autoscooter): an das Chassis schweißen
		if parent ~= model and parent:IsA("Model") and parent.PrimaryPart and parent.PrimaryPart.Name == "Chassis" then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = parent.PrimaryPart
			weld.Part1 = clone
			weld.Parent = clone
		end
	end
	model:SetAttribute("Meshed", true)
	return true
end

-- Ein Teil sichtbar/unsichtbar schalten. Funktioniert mit und ohne detailliertes Mesh
-- (bei Mesh-Teilen wie Bowling-Pins wird das angeschweißte Mesh geschaltet).
function MeshLibrary.SetVisible(part, visible)
	if part:GetAttribute("MeshProxy") then
		for _, child in ipairs(part:GetChildren()) do
			if child:IsA("BasePart") then
				child.Transparency = visible and (child:GetAttribute("BaseTransparency") or 0) or 1
			end
		end
	else
		part.Transparency = visible and 0 or 1
	end
end

-- Server: Modelle aus ServerStorage/AssetIds laden. Wartet höchstens maxWait Sekunden.
function MeshLibrary.LoadAll(maxWait)
	assert(RunService:IsServer(), "MeshLibrary.LoadAll nur auf dem Server")
	local target = ensureFolder()
	-- 1) In die Spieldatei eingebackene Modelle (Studio-Plugin "Modelle einbacken"): sofort da, live sicher
	local baked = 0
	local serverFolder = game:GetService("ServerStorage"):FindFirstChild(FOLDER_NAME)
	if serverFolder then
		for _, child in ipairs(serverFolder:GetChildren()) do
			local want = AssetIds.Models[child.Name]
			local stamp = child:GetAttribute("AssetId")
			-- veraltete Kopie (ID inzwischen geändert) nicht nehmen, dann lieber frisch laden
			if not target:FindFirstChild(child.Name) and (stamp == nil or stamp == want) then
				child.Parent = target
				baked = baked + 1
			end
		end
	end
	-- 2) Rest per InsertService nachladen (live nur für freigegebene Modelle des Spielbesitzers)
	local pending = 0
	local failed = {}
	local InsertService = game:GetService("InsertService")
	for itemId, assetId in pairs(AssetIds.Models) do
		if type(assetId) == "number" and assetId > 0 and not target:FindFirstChild(itemId) then
			pending = pending + 1
			task.spawn(function()
				local ok, result
				for attempt = 1, 3 do
					ok, result = pcall(function()
						return InsertService:LoadAsset(assetId)
					end)
					if ok and result then
						break
					end
					task.wait(attempt)
				end
				if ok and result then
					-- LoadAsset liefert ein Modell, in dem das eigentliche Modell steckt
					-- (nur wenn es das einzige Kind ist; sonst das ganze Paket nehmen)
					local kids = result:GetChildren()
					local inner = result
					if #kids == 1 and kids[1]:IsA("Model") then
						inner = kids[1]
					end
					inner.Name = itemId
					inner.Parent = target
					if inner ~= result then
						result:Destroy()
					end
				else
					table.insert(failed, itemId)
					warn(("[MeshLibrary] Modell %s (Asset %d) konnte nicht geladen werden: %s"):format(itemId, assetId, tostring(result)))
				end
				pending = pending - 1
			end)
		end
	end
	local started = os.clock()
	while pending > 0 and os.clock() - started < (maxWait or 60) do
		task.wait(0.1)
	end
	local count = #target:GetChildren()
	local withId = 0
	for _, assetId in pairs(AssetIds.Models) do
		if type(assetId) == "number" and assetId > 0 then
			withId = withId + 1
		end
	end
	if pending > 0 then
		warn(("[MeshLibrary] %d Modelle nach %d s noch nicht geladen: Platzhalter-Optik für diese Teile."):format(pending, maxWait or 60))
	end
	if #failed > 0 then
		warn("[MeshLibrary] Live nicht ladbar: " .. table.concat(failed, ", ")
			.. " -> Spieldatei in Studio öffnen, Plugin 'Modelle einbacken' laufen lassen, dann veröffentlichen.")
	end
	if count > 0 then
		print(("[MeshLibrary] %d detaillierte Modelle bereit (%d eingebacken, %d IDs eingetragen)"):format(count, baked, withId))
	elseif withId == 0 then
		warn("[MeshLibrary] Keine Modell-IDs eingetragen: Platzhalter-Optik. SPIEL-AKTUALISIEREN.bat ausführen und die NEUE .rbxlx veröffentlichen.")
	else
		warn(("[MeshLibrary] %d IDs eingetragen, aber kein Modell geladen (siehe Fehler oben)."):format(withId))
	end
	return count
end

return MeshLibrary
