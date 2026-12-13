--[[
	Bau-Modus auf dem Client:
	- Vorschau ("Geist") folgt Maus bzw. Fingertipp, rastet aufs Raster ein, grün = frei / rot = blockiert
	- PC: Klick platziert (Wege: gedrückt halten und ziehen), R dreht, Q beendet
	- Touch: Tippen setzt die Vorschau, ✔ platziert; 1x1-Teile werden direkt beim Tippen gesetzt
	- Abriss-Modus und Anklicken eigener Bauteile (öffnet das Verwalten-Fenster)
	- Bau-Kamera: Im Bau-/Abriss-Modus (und bei offenem Baumenü) steht die Figur still, die Kamera
	  zoomt in eine Schrägansicht von oben. Handy: mit einem Finger die Karte verschieben (das Objekt bleibt
	  in der Bildmitte), zwei Finger = zoomen, Objekt antippen/ziehen = verschieben. PC: WASD/Pfeile
	  verschieben, Mausrad zoomt.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local GridUtil = require(Shared.GridUtil)
local PlotShapes = require(Shared.PlotShapes)
local ModelFactory = require(Shared.ModelFactory)
local Remotes = require(Shared.Remotes)

local State = require(script.Parent.State)

local BuildController = {}

local player = Players.LocalPlayer
local Controllers

local mode = nil -- nil | "place" | "demolish"
local currentItem = nil
local rotation = 0
local ghost = nil
local highlight = nil
local anchorX, anchorZ = nil, nil
local valid = false
local pointerPos = nil -- letzte Bildschirmposition (Touch)
local dragging = false
local lastPlacedKey = nil
local hoverModel = nil
local hoverHighlight = nil
local busy = false

-- 1x1-Teile (Wege, Wasser, Hecken, Beete, Zäune, Laternen ...) kann man als Linie ziehen
local function itemIsBrush(def)
	return def ~= nil and def.size[1] == 1 and def.size[2] == 1 and not def.special
end

local function isTouch()
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

local function myPlot()
	return State.MyPlot()
end

-- Belegung aus den Attributen der Modelle im eigenen Grundstück
local function occupancy(plot)
	local occupied = {}
	local ids = {}
	-- Ebenen: Boden/Wasser, Brücken, Möbel auf Wegen
	for pass = 1, 3 do
		for _, model in ipairs(plot.Items:GetChildren()) do
			local x, z = model:GetAttribute("X"), model:GetAttribute("Z")
			local w, d = model:GetAttribute("W"), model:GetAttribute("D")
			local uid = model:GetAttribute("Uid")
			if x and w and Catalog.Layer(model:GetAttribute("ItemId") or "") == pass then
				ids[uid] = model:GetAttribute("ItemId")
				for ix = x, x + w - 1 do
					for iz = z, z + d - 1 do
						occupied[GridUtil.Key(ix, iz)] = uid
					end
				end
			end
		end
	end
	return occupied, ids
end

local function screenRay(screenPos, include)
	local camera = workspace.CurrentCamera
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	return workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
end

local function currentScreenPos()
	if isTouch() then
		if pointerPos then
			return pointerPos
		end
		local size = workspace.CurrentCamera.ViewportSize
		return Vector2.new(size.X / 2, size.Y / 2)
	end
	return UserInputService:GetMouseLocation()
end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	highlight = nil
	if Controllers then
		Controllers.UI.DetachGhostControls()
	end
end

local function makeGhost(itemId)
	clearGhost()
	local model = ModelFactory.Build(itemId)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			if d.Transparency < 1 then
				d.Transparency = math.max(d.Transparency, 0.35)
			end
		elseif d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("PointLight") then
			d:Destroy()
		end
	end
	-- Grundfläche sichtbar machen (und anfassbar zum Ziehen)
	local base = model.PrimaryPart
	base.Transparency = 0.5
	base.CanQuery = true
	highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.55
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = model
	model.Parent = workspace.CurrentCamera
	ghost = model
	local height = math.min(model:GetExtentsSize().Y, 30)
	Controllers.UI.AttachGhostControls(base, height)
end

local function updateGhost()
	local plot = myPlot()
	if not plot or not ghost then
		return
	end
	local floor = plot:FindFirstChild("Floor")
	local plotCF = plot:GetAttribute("GridCFrame")
	if not floor or not plotCF then
		return
	end
	local result = screenRay(currentScreenPos(), { floor })
	if not result then
		ghost.Parent = nil
		anchorX = nil
		return
	end
	ghost.Parent = workspace.CurrentCamera
	local w, d = GridUtil.Footprint(currentItem, rotation)
	-- Grundstücksform (Standard, Groß, Riesig; ggf. nur die eigene, gekaufte Teilfläche)
	local shape = PlotShapes.ForPlot(plot:GetAttribute("Tier"), plot:GetAttribute("BuildTier"))
	local x, z = GridUtil.WorldToAnchor(plotCF, result.Position, w, d)
	x = math.clamp(x, 0, shape.w - w)
	z = math.clamp(z, 0, shape.d - d)
	anchorX, anchorZ = x, z
	ghost:PivotTo(GridUtil.ItemCFrame(plotCF, currentItem, x, z, rotation))
	local def = Catalog.Get(currentItem)
	local cost = Controllers.UI.ItemCost(currentItem, def)
	local occupied, ids = occupancy(plot)
	local allow = function(uid)
		return Catalog.CanStackOn(currentItem, ids[uid] or "")
	end
	valid = GridUtil.IsFree(occupied, x, z, w, d, nil, allow, shape)
		and State.data.coins >= cost
		and State.LevelOk(currentItem, def)
	if highlight then
		highlight.FillColor = valid and Color3.fromRGB(80, 230, 120) or Color3.fromRGB(240, 70, 70)
		highlight.OutlineColor = valid and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 200, 200)
	end
end

local function place()
	if mode ~= "place" or not anchorX or busy then
		return
	end
	local key = GridUtil.Key(anchorX, anchorZ)
	if not valid then
		if not dragging then
			local def = Catalog.Get(currentItem)
			if State.data.coins < Controllers.UI.ItemCost(currentItem, def) then
				Controllers.UI.Toast(State.T("msg_not_enough_coins"), Controllers.UI.Colors.red)
			end
		end
		return
	end
	busy = true
	lastPlacedKey = key
	local itemId, x, z, r = currentItem, anchorX, anchorZ, rotation
	task.spawn(function()
		local ok, messageKey = Remotes.Get("Place"):InvokeServer(itemId, x, z, r)
		busy = false
		if not ok and messageKey then
			local def = Catalog.Get(itemId)
			Controllers.UI.Toast(State.T(messageKey, def.rep), Controllers.UI.Colors.red)
		end
		-- Specials: nach der Platzierung zurück zum Menü
		if ok and Catalog.Get(itemId).special then
			BuildController.Exit()
		end
	end)
end

---------------------------------------------------------------------------
-- Linien ziehen (Wege, Hecken ...): jedes Feld kommt in eine Warteschlange und wird der Reihe nach
-- gebaut, damit beim schnellen Ziehen kein Feld verloren geht.
---------------------------------------------------------------------------
local queue = {}
local queued = {} -- [key] = true, solange das Feld unterwegs ist
local working = false
local drawing = false
local lastCell = nil
local lastToastAt = 0

local function toastOnce(text)
	if os.clock() - lastToastAt > 1.5 then
		lastToastAt = os.clock()
		Controllers.UI.Toast(text, Controllers.UI.Colors.red)
	end
end

local function runQueue()
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #queue > 0 do
			local job = table.remove(queue, 1)
			local ok, messageKey = Remotes.Get("Place"):InvokeServer(job.itemId, job.x, job.z, job.r)
			queued[GridUtil.Key(job.x, job.z)] = nil
			if not ok and messageKey then
				toastOnce(State.T(messageKey, Catalog.Get(job.itemId).rep))
			end
		end
		working = false
	end)
end

local function paintCell(x, z)
	local plot = myPlot()
	if mode ~= "place" or not plot or not currentItem then
		return
	end
	local key = GridUtil.Key(x, z)
	if queued[key] then
		return
	end
	local def = Catalog.Get(currentItem)
	local shape = PlotShapes.ForPlot(plot:GetAttribute("Tier"), plot:GetAttribute("BuildTier"))
	local occupied, ids = occupancy(plot)
	local allow = function(uid)
		return Catalog.CanStackOn(currentItem, ids[uid] or "")
	end
	if not GridUtil.IsFree(occupied, x, z, 1, 1, nil, allow, shape) then
		return
	end
	if not State.LevelOk(currentItem, def) then
		return
	end
	local cost = Controllers.UI.ItemCost(currentItem, def)
	if State.data.coins < cost * (#queue + 1) then
		toastOnce(State.T("msg_not_enough_coins"))
		return
	end
	queued[key] = true
	table.insert(queue, { itemId = currentItem, x = x, z = z, r = rotation })
	runQueue()
end

-- vom letzten Feld bis zum aktuellen Feld lückenlos auffüllen (Schritt für Schritt, ohne Diagonalen)
local function paintTo(x, z)
	if not lastCell then
		paintCell(x, z)
		lastCell = { x, z }
		return
	end
	local cx, cz = lastCell[1], lastCell[2]
	local steps = 0
	while (cx ~= x or cz ~= z) and steps < 200 do
		steps = steps + 1
		if math.abs(x - cx) >= math.abs(z - cz) then
			cx = cx + ((x > cx) and 1 or -1)
		else
			cz = cz + ((z > cz) and 1 or -1)
		end
		paintCell(cx, cz)
	end
	lastCell = { x, z }
end

local function startDrawing()
	drawing = true
	lastCell = nil
end

local function stopDrawing()
	drawing = false
	lastCell = nil
end

---------------------------------------------------------------------------
-- Eigene Bauteile finden (Abriss / Verwalten)
---------------------------------------------------------------------------
local function itemAt(screenPos, includeEntrance)
	local plot = myPlot()
	if not plot then
		return nil
	end
	local include = { plot.Items }
	local entrance = plot:FindFirstChild("Entrance")
	if includeEntrance and entrance then
		table.insert(include, entrance)
	end
	local result = screenRay(screenPos, include)
	if not result then
		return nil
	end
	if entrance and result.Instance:IsDescendantOf(entrance) then
		return "Entrance"
	end
	local inst = result.Instance
	while inst and inst.Parent ~= plot.Items do
		inst = inst.Parent
	end
	if inst and inst:GetAttribute("Uid") then
		return inst
	end
	return nil
end

local function setHover(model)
	if hoverModel == model then
		return
	end
	hoverModel = model
	if hoverHighlight then
		hoverHighlight:Destroy()
		hoverHighlight = nil
	end
	if model then
		hoverHighlight = Instance.new("Highlight")
		hoverHighlight.FillColor = Color3.fromRGB(240, 70, 70)
		hoverHighlight.FillTransparency = 0.5
		hoverHighlight.Adornee = model
		hoverHighlight.Parent = workspace.CurrentCamera
	end
end

local function demolish(model)
	if not model or busy then
		return
	end
	busy = true
	local uid = model:GetAttribute("Uid")
	task.spawn(function()
		local ok, key = Remotes.Get("Remove"):InvokeServer(uid)
		busy = false
		if not ok and key then
			Controllers.UI.Toast(State.T(key), Controllers.UI.Colors.red)
		end
	end)
end


---------------------------------------------------------------------------
-- Figur festhalten + Bau-Kamera
---------------------------------------------------------------------------
local controls = nil
local frozen = false
local savedWalk, savedJump = nil, nil

local function getControls()
	if controls == nil then
		local ok, result = pcall(function()
			local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
			return module:GetControls()
		end)
		controls = ok and result or false
	end
	return controls or nil
end

local function freezeCharacter(on)
	if on == frozen then
		return
	end
	frozen = on
	local c = getControls()
	if c then
		pcall(function()
			if on then
				c:Disable()
			else
				c:Enable()
			end
		end)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if on then
			savedWalk, savedJump = humanoid.WalkSpeed, humanoid.JumpPower
			humanoid.WalkSpeed = 0
			humanoid.JumpPower = 0
			humanoid:Move(Vector3.zero)
		else
			if savedWalk and humanoid.WalkSpeed == 0 then
				humanoid.WalkSpeed = savedWalk
			end
			if savedJump and humanoid.JumpPower == 0 then
				humanoid.JumpPower = savedJump
			end
		end
	end
end

local buildCam = {
	active = false,
	focus = nil, -- Punkt am Boden, auf den die Kamera schaut
	dist = 80,
	yaw = 0,
	pitch = math.rad(55),
	panInput = nil,
	panLast = nil,
}
local MIN_DIST, MAX_DIST = 28, 190

local function plotBounds()
	local plot = myPlot()
	local plotCF = plot and plot:GetAttribute("GridCFrame")
	if not plotCF then
		return nil
	end
	local shape = PlotShapes.ForPlot(plot:GetAttribute("Tier"), plot:GetAttribute("BuildTier"))
	local half = Config.GRID * Config.CELL / 2
	return plotCF, -half - 8, shape.w * Config.CELL - half + 8, -half - 8, shape.d * Config.CELL - half + 8
end

local function clampFocus(focus)
	local plotCF, minX, maxX, minZ, maxZ = plotBounds()
	if not plotCF then
		return focus
	end
	local p = plotCF:PointToObjectSpace(focus)
	return plotCF * Vector3.new(math.clamp(p.X, minX, maxX), 0, math.clamp(p.Z, minZ, maxZ))
end

local function camTarget()
	local offset = CFrame.Angles(0, buildCam.yaw, 0) * CFrame.Angles(-buildCam.pitch, 0, 0) * Vector3.new(0, 0, buildCam.dist)
	return CFrame.lookAt(buildCam.focus + offset, buildCam.focus)
end

local function startBuildCamera()
	freezeCharacter(true)
	if buildCam.active then
		return
	end
	local camera = workspace.CurrentCamera
	local plotCF, minX, maxX, minZ, maxZ = plotBounds()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local focus
	if plotCF then
		local center = plotCF * Vector3.new((minX + maxX) / 2, 0, (minZ + maxZ) / 2)
		focus = center
		if root then
			-- in der Nähe des Spielers anfangen, wenn er auf/an seinem Grundstück steht
			local near = clampFocus(Vector3.new(root.Position.X, center.Y, root.Position.Z))
			if (near - Vector3.new(root.Position.X, center.Y, root.Position.Z)).Magnitude < 20 then
				focus = near
			end
		end
	else
		focus = root and root.Position or camera.Focus.Position
	end
	local look = camera.CFrame.LookVector
	buildCam.yaw = math.atan2(-look.X, -look.Z)
	buildCam.focus = focus
	buildCam.dist = 80
	buildCam.active = true
	camera.CameraType = Enum.CameraType.Scriptable
end

local function stopBuildCamera()
	freezeCharacter(false)
	if not buildCam.active then
		return
	end
	buildCam.active = false
	buildCam.panInput = nil
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

-- Karte um eine Bildschirm-Strecke verschieben (Finger zieht den Boden mit)
local function panBy(screenDelta)
	local camera = workspace.CurrentCamera
	local h = camera.ViewportSize.Y
	local worldPerPixel = 2 * buildCam.dist * math.tan(math.rad(camera.FieldOfView) / 2) / h
	local right = Vector3.new(math.cos(buildCam.yaw), 0, -math.sin(buildCam.yaw))
	local forward = Vector3.new(-math.sin(buildCam.yaw), 0, -math.cos(buildCam.yaw))
	buildCam.focus = clampFocus(buildCam.focus - right * screenDelta.X * worldPerPixel + forward * screenDelta.Y * worldPerPixel * 1.3)
end

function BuildController.UpdateMenuFreeze(menuOpen)
	-- Baumenü offen: Figur bleibt stehen (Wischen im Menü bewegt sie nicht mehr)
	if mode then
		return
	end
	freezeCharacter(menuOpen)
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------
function BuildController.Enter(itemId)
	BuildController.Exit()
	if not myPlot() then
		Controllers.UI.Toast(State.T("msg_choose_plot"), Controllers.UI.Colors.red)
		if Controllers.Land then
			Controllers.Land.OpenMap()
		end
		return
	end
	mode = "place"
	currentItem = itemId
	pointerPos = nil
	startBuildCamera()
	makeGhost(itemId)
	Controllers.UI.ShowBuildHud(itemId, false)
end

function BuildController.EnterDemolish()
	BuildController.Exit()
	mode = "demolish"
	startBuildCamera()
	Controllers.UI.ShowBuildHud(nil, true)
end

function BuildController.Exit()
	stopBuildCamera()
	stopDrawing()
	mode = nil
	currentItem = nil
	dragging = false
	clearGhost()
	setHover(nil)
	Controllers.UI.HideBuildHud()
end

function BuildController.Rotate(direction)
	if mode == "place" then
		rotation = (rotation + (direction or 1)) % 4
		updateGhost()
	end
end

function BuildController.PlaceCurrent()
	updateGhost()
	place()
end

function BuildController.IsBuilding()
	return mode ~= nil
end

function BuildController.Init(controllers)
	Controllers = controllers

	RunService.RenderStepped:Connect(function(dt)
		if buildCam.active then
			-- PC: WASD / Pfeile verschieben die Karte
			if not UserInputService:GetFocusedTextBox() then
				local move = Vector2.zero
				if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
					move = move + Vector2.new(0, 1)
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
					move = move + Vector2.new(0, -1)
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
					move = move + Vector2.new(1, 0)
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
					move = move + Vector2.new(-1, 0)
				end
				if move.Magnitude > 0 then
					panBy(move * 900 * dt)
				end
			end
			local camera = workspace.CurrentCamera
			if camera.CameraType ~= Enum.CameraType.Scriptable then
				camera.CameraType = Enum.CameraType.Scriptable
			end
			camera.CFrame = camera.CFrame:Lerp(camTarget(), math.min(1, dt * 10))
		end
		if mode == "place" then
			updateGhost()
			if drawing and anchorX then
				paintTo(anchorX, anchorZ)
			end
		elseif mode == "demolish" and not isTouch() then
			setHover(itemAt(UserInputService:GetMouseLocation()))
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			local mousePos = UserInputService:GetMouseLocation()
			if mode == "place" then
				if itemIsBrush(Catalog.Get(currentItem)) then
					-- Maus gedrückt halten und ziehen = Linie bauen
					updateGhost()
					startDrawing()
					if anchorX then
						paintTo(anchorX, anchorZ)
					end
				else
					place()
				end
			elseif mode == "demolish" then
				demolish(itemAt(mousePos))
			else
				local model = itemAt(mousePos, true)
				if model == "Entrance" then
					Controllers.UI.RenamePark()
				elseif model then
					Controllers.UI.OpenManage(model)
				end
			end
		elseif input.KeyCode == Enum.KeyCode.R then
			BuildController.Rotate()
		elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.Escape then
			if mode then
				BuildController.Exit()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			stopDrawing()
		end
	end)

	UserInputService.TouchTap:Connect(function(positions, processed)
		if processed or not isTouch() then
			return
		end
		local pos = positions[1]
		-- Touch-Koordinaten sind ohne GUI-Inset, Raycast nutzt Viewport-Koordinaten
		local inset = GuiService:GetGuiInset()
		local screen = Vector2.new(pos.X, pos.Y) + inset
		if mode == "place" then
			pointerPos = screen
			updateGhost()
			-- 1x1-Teile: jeder Tipp setzt sofort ein Teil
			if itemIsBrush(Catalog.Get(currentItem)) and anchorX then
				paintCell(anchorX, anchorZ)
			end
		elseif mode == "demolish" then
			demolish(itemAt(screen))
		else
			local model = itemAt(screen, true)
			if model == "Entrance" then
				Controllers.UI.RenamePark()
			elseif model then
				Controllers.UI.OpenManage(model)
			end
		end
	end)

	-- Touch:
	-- - 1 Finger auf dem Objekt: Objekt ziehen (1x1-Teile: Linie bauen)
	-- - 1 Finger kurz halten (0,3 s) und dann ziehen: bei 1x1-Teilen Linie bauen
	-- - 1 Finger wischen: Karte verschieben
	-- - 2 Finger: zoomen (auseinander/zusammen) und Blickwinkel drehen (Finger drehen)
	local dragInput = nil -- Objekt ziehen / Linie bauen
	local hold = nil -- { input, start, pos }
	local touches = {}
	local function touchCount()
		local n = 0
		for _ in pairs(touches) do
			n = n + 1
		end
		return n
	end
	local function cancelOneFinger()
		if dragInput then
			dragInput = nil
			stopDrawing()
		end
		hold = nil
		buildCam.panInput = nil
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if processed or not buildCam.active then
			return
		end
		touches[input] = true
		if touchCount() >= 2 then
			-- zweiter Finger: Kamera-Geste, nichts bauen
			cancelOneFinger()
			return
		end
		local inset = GuiService:GetGuiInset()
		local screen = Vector2.new(input.Position.X, input.Position.Y) + inset
		local brush = mode == "place" and itemIsBrush(Catalog.Get(currentItem))
		if mode == "place" and ghost and screenRay(screen, { ghost }) then
			dragInput = input
			pointerPos = screen
			if brush then
				updateGhost()
				startDrawing()
			end
		else
			buildCam.panInput = input
			buildCam.panLast = Vector2.new(input.Position.X, input.Position.Y)
			buildCam.panMoved = 0
			if brush then
				hold = { input = input, start = os.clock(), pos = screen }
			end
		end
	end)
	-- Gedrückt halten erkennen
	RunService.Heartbeat:Connect(function()
		if hold and buildCam.panMoved and buildCam.panMoved <= 12 and os.clock() - hold.start >= 0.3 and mode == "place" then
			dragInput = hold.input
			pointerPos = hold.pos
			hold = nil
			buildCam.panInput = nil
			updateGhost()
			startDrawing()
		end
	end)
	UserInputService.InputChanged:Connect(function(input, processed)
		if input == dragInput then
			local inset = GuiService:GetGuiInset()
			pointerPos = Vector2.new(input.Position.X, input.Position.Y) + inset
		elseif input == buildCam.panInput and not buildCam.pinching then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			local delta = pos - buildCam.panLast
			buildCam.panLast = pos
			buildCam.panMoved = (buildCam.panMoved or 0) + delta.Magnitude
			if buildCam.panMoved > 12 then
				hold = nil
				-- Objekt bleibt in der Bildmitte, die Karte gleitet darunter
				pointerPos = nil
				panBy(delta)
			end
		elseif buildCam.active and input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
			buildCam.dist = math.clamp(buildCam.dist * (1 - input.Position.Z * 0.12), MIN_DIST, MAX_DIST)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		touches[input] = nil
		if input == dragInput then
			dragInput = nil
			stopDrawing()
		end
		if input == buildCam.panInput then
			buildCam.panInput = nil
		end
		if hold and hold.input == input then
			hold = nil
		end
	end)
	-- zwei Finger auseinander/zusammen: zoomen
	local pinchStartDist = nil
	UserInputService.TouchPinch:Connect(function(_, scale, _, state, processed)
		if not buildCam.active or processed then
			return
		end
		if state == Enum.UserInputState.Begin then
			pinchStartDist = buildCam.dist
			buildCam.pinching = true
			cancelOneFinger()
		elseif state == Enum.UserInputState.Change and pinchStartDist then
			buildCam.dist = math.clamp(pinchStartDist / math.max(scale, 0.05), MIN_DIST, MAX_DIST)
		else
			pinchStartDist = nil
			buildCam.pinching = false
		end
	end)
	-- zwei Finger drehen: Blickwinkel drehen (nur die Kamera, nicht das Objekt)
	local rotateStartYaw = nil
	UserInputService.TouchRotate:Connect(function(_, rotation, _, state, processed)
		if not buildCam.active or processed then
			return
		end
		if state == Enum.UserInputState.Begin then
			rotateStartYaw = buildCam.yaw
			cancelOneFinger()
		elseif state == Enum.UserInputState.Change and rotateStartYaw then
			buildCam.yaw = rotateStartYaw + math.rad(rotation)
		else
			rotateStartYaw = nil
		end
	end)
	-- Springen im Bau-Modus aus
	ContextActionService:BindActionAtPriority("BuildNoJump", function()
		if frozen then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.Space)
	player.CharacterAdded:Connect(function()
		if frozen then
			frozen = false
			savedWalk, savedJump = nil, nil
			task.defer(function()
				if mode then
					freezeCharacter(true)
				end
			end)
		end
	end)
end

return BuildController
