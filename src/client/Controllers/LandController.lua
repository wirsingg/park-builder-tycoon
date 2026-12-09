--[[
	Parkwelt auf dem Client:
	- 🗺️ Karte mit allen Grundstücken (frei / vergeben / deins), Info-Karte mit Hingehen, Anschauen,
	  Hier bauen / Umziehen / Kaufen
	- Erkundungstour: Ein Bus fährt die Ringstraße ab und hält an jedem freien Grundstück
	  (nur auf diesem Client sichtbar, die Spielfigur wartet an der Haltestelle)
	- Weltkarte auf der Tafel am Platz
	- Schilder "Zu verkaufen", Haltestelle und Kartentafel öffnen das Passende (ProximityPrompts)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local WorldLayout = require(Shared.WorldLayout)
local WorldModels = require(Shared.WorldModels)
local PlotShapes = require(Shared.PlotShapes)
local State = require(script.Parent.State)

local LandController = {}

local player = Players.LocalPlayer
local Controllers
local UI

local CELL = Config.CELL
local MAP_EXTENT = 900 -- Karte zeigt -900..900 Studs
local TIER_COLORS = {
	S = Color3.fromRGB(150, 225, 110),
	L = Color3.fromRGB(255, 205, 90),
	XL = Color3.fromRGB(255, 140, 185),
}
local TAKEN_COLOR = Color3.fromRGB(175, 175, 185)
local MINE_COLOR = Color3.fromRGB(120, 170, 255)

local mapPanel, mapHolder, infoFrame, mapTitle, quickButton
local selected = nil
local mapDrawn = nil -- { plots = { [index] = { frames, button } }, marker }
local boardDrawn = nil
local tour = nil
local lookState = nil

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------
local function rotQ(q, x, z)
	local a = q * math.pi / 2
	local c, s = math.floor(math.cos(a) + 0.5), math.floor(math.sin(a) + 0.5)
	return x * c + z * s, -x * s + z * c
end

local function layoutOf(index)
	for _, p in ipairs(WorldLayout.Plots) do
		if p.index == index then
			return p
		end
	end
	return nil
end

-- Studs ab Rasterecke des Grundstücks -> Welt (x, z)
local function plotToWorld(p, lx, lz)
	local shape = PlotShapes.Get(p.tier)
	local W, D = shape.w * CELL, shape.d * CELL
	local ox, oz = rotQ(p.q, lx - W / 2, lz - D / 2)
	return p.cx + ox, p.cz + oz
end

local function statusOf(index)
	local folder = ReplicatedStorage:FindFirstChild("PlotStatus")
	local s = folder and folder:FindFirstChild("P" .. index)
	if not s then
		return { owner = 0, name = "", park = "", isCopy = false, rating = 0 }
	end
	return {
		owner = s:GetAttribute("OwnerUserId") or 0,
		name = s:GetAttribute("OwnerName") or "",
		park = s:GetAttribute("ParkName") or "",
		isCopy = s:GetAttribute("IsCopy") == true,
		rating = s:GetAttribute("Rating") or 0,
	}
end

local function myPlotIndex()
	return State.data and State.data.plotIndex or 0
end

local function maxTier()
	return (State.data and State.data.maxTier) or "S"
end

local function tierName(tier)
	return State.T("tier_" .. tier)
end

local function tierDesc(tier)
	local shape = PlotShapes.Get(tier)
	local factor = string.format("%.1f", shape.cells / 1600)
	if State.Lang() == "de" then
		factor = factor:gsub("%.", ",")
	end
	return State.T("tier_desc_" .. tier, factor)
end

local function freeCount()
	local n = 0
	for _, p in ipairs(WorldLayout.Plots) do
		if statusOf(p.index).owner == 0 then
			n = n + 1
		end
	end
	return n
end

local function frontDir(p)
	local fx, fz = rotQ(p.q, 0, 1)
	return Vector3.new(fx, 0, fz)
end

local function plotCenter(p)
	return Vector3.new(p.cx, 0, p.cz)
end

local function streamAround(position)
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(position, 4)
		end)
	end)
end

local function controls(enabled)
	pcall(function()
		local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
		local c = module:GetControls()
		if enabled then
			c:Enable()
		else
			c:Disable()
		end
	end)
end

---------------------------------------------------------------------------
-- Karte zeichnen (in jeden Rahmen: Bildschirm-Karte und Tafel am Platz)
---------------------------------------------------------------------------
local function drawMap(holder, interactive, onSelect)
	holder:ClearAllChildren()
	local create = UI.Create
	local function toUDim(x, z)
		return UDim2.fromScale((x + MAP_EXTENT) / (2 * MAP_EXTENT), (z + MAP_EXTENT) / (2 * MAP_EXTENT))
	end
	local function rect(x1, z1, x2, z2, color, z, parent, name)
		return create("Frame", {
			Name = name or "R",
			Position = toUDim(math.min(x1, x2), math.min(z1, z2)),
			Size = UDim2.fromScale(math.abs(x2 - x1) / (2 * MAP_EXTENT), math.abs(z2 - z1) / (2 * MAP_EXTENT)),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = z or 1,
			Parent = parent or holder,
		})
	end
	holder.BackgroundColor3 = Color3.fromRGB(140, 130, 120) -- Berge
	local wall = WorldLayout.WALL
	local land = rect(-wall, -wall, wall, wall, Color3.fromRGB(104, 184, 86), 1)
	UI.Corner(24).Parent = land
	-- Wald-Gürtel etwas dunkler
	local ring = WorldLayout.RING + WorldLayout.ROAD_W / 2
	rect(-ring, -ring, ring, ring, Color3.fromRGB(118, 196, 98), 1)
	-- Straßen
	local asphalt = Color3.fromRGB(80, 82, 90)
	local aw = WorldLayout.ASPHALT_W / 2
	for _, r in ipairs(WorldLayout.Roads) do
		if r[1] == r[3] then
			rect(r[1] - aw, r[2], r[3] + aw, r[4], asphalt, 2)
		else
			rect(r[1], r[2] - aw, r[3], r[4] + aw, asphalt, 2)
		end
	end
	for _, j in ipairs(WorldLayout.Junctions) do
		rect(j[1] - aw, j[2] - aw, j[1] + aw, j[2] + aw, asphalt, 2)
	end
	for _, c in ipairs(WorldLayout.Curves) do
		for i = 0, 5 do
			local a = math.rad(c[4] + (c[5] - c[4]) * (i + 0.5) / 6)
			local x, z = c[1] + math.cos(a) * c[3], c[2] + math.sin(a) * c[3]
			local len = c[3] * math.rad(math.abs(c[5] - c[4])) / 6 + 6
			local f = rect(x - len / 2, z - aw, x + len / 2, z + aw, asphalt, 2)
			f.Rotation = math.deg(a) + 90
		end
	end
	-- Platz, Seen, Parkplätze
	local P = WorldLayout.PLAZA
	rect(-P, -P, P, P, Color3.fromRGB(240, 225, 205), 2)
	local fountain = rect(-14, -14, 14, 14, Color3.fromRGB(80, 170, 235), 3)
	UI.Corner(100).Parent = fountain
	for _, lake in ipairs(WorldLayout.Lakes) do
		local f = rect(lake[1] - lake[3], lake[2] - lake[3], lake[1] + lake[3], lake[2] + lake[3], Color3.fromRGB(80, 170, 235), 2)
		create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = f })
	end
	for _, lot in ipairs(WorldLayout.Lots) do
		local r = lot.rect
		rect(r[1], r[2], r[3], r[4], Color3.fromRGB(110, 112, 120), 2)
	end
	-- Haltestelle
	local stop = WorldLayout.Plaza.tourStop
	local stopIcon = UI.Label({ Text = "🚌", Position = toUDim(stop[1] + 10, stop[2]), Size = UDim2.fromScale(0.05, 0.05), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6, Parent = holder, MaxTextSize = 40 })
	stopIcon.Name = "StopIcon"

	local drawn = { plots = {} }
	for _, p in ipairs(WorldLayout.Plots) do
		local shape = PlotShapes.Get(p.tier)
		local entry = { frames = {}, layout = p }
		local minX, minZ, maxX, maxZ = math.huge, math.huge, -math.huge, -math.huge
		for _, r in ipairs(PlotShapes.Rects(shape)) do
			local ax, az = plotToWorld(p, r.x1 * CELL, r.z1 * CELL)
			local bx, bz = plotToWorld(p, r.x2 * CELL, r.z2 * CELL)
			local f = rect(ax, az, bx, bz, TIER_COLORS[p.tier], 3)
			table.insert(entry.frames, f)
			minX, minZ = math.min(minX, ax, bx), math.min(minZ, az, bz)
			maxX, maxZ = math.max(maxX, ax, bx), math.max(maxZ, az, bz)
		end
		-- Eingang
		local gate = rect(p.gateX - 10, p.gateZ - 10, p.gateX + 10, p.gateZ + 10, Color3.fromRGB(255, 255, 255), 4)
		UI.Corner(100).Parent = gate
		entry.gate = gate
		local cx, cz = (minX + maxX) / 2, (minZ + maxZ) / 2
		local labelFrame = UI.Label({
			Text = "",
			Position = toUDim(cx, cz),
			Size = UDim2.fromScale((maxX - minX) / (2 * MAP_EXTENT) * 0.9, 0.06),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 5,
			Parent = holder,
			MaxTextSize = 22,
		})
		entry.label = labelFrame
		if interactive then
			local b = create("TextButton", {
				Name = "PlotButton" .. p.index,
				Text = "",
				BackgroundTransparency = 1,
				Position = toUDim(minX, minZ),
				Size = UDim2.fromScale((maxX - minX) / (2 * MAP_EXTENT), (maxZ - minZ) / (2 * MAP_EXTENT)),
				ZIndex = 7,
				Parent = holder,
			})
			b.Activated:Connect(function()
				onSelect(p.index)
			end)
			entry.button = b
		end
		drawn.plots[p.index] = entry
	end
	-- Spieler-Punkt
	local marker = create("Frame", {
		Name = "Me",
		Size = UDim2.fromOffset(14, 14),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(255, 70, 70),
		ZIndex = 9,
		Parent = holder,
	}, { UI.Corner(7), UI.Stroke(Color3.new(1, 1, 1), 2) })
	drawn.marker = marker
	drawn.toUDim = toUDim
	return drawn
end

local function refreshMapColors(drawn, highlight)
	if not drawn then
		return
	end
	local mine = myPlotIndex()
	for index, entry in pairs(drawn.plots) do
		local st = statusOf(index)
		local color
		local text
		if index == mine then
			color = MINE_COLOR
			text = "⭐ " .. index
		elseif st.owner ~= 0 then
			color = TAKEN_COLOR
			text = index .. " · " .. st.name
		else
			color = TIER_COLORS[entry.layout.tier]
			text = index .. " · " .. State.T("tier_short_" .. entry.layout.tier) .. " · " .. State.T("land_free")
		end
		for _, f in ipairs(entry.frames) do
			f.BackgroundColor3 = color
			f.BackgroundTransparency = (highlight and highlight ~= index) and 0.25 or 0
		end
		entry.label.Text = text
		entry.gate.BackgroundColor3 = (highlight == index) and Color3.fromRGB(255, 70, 70) or Color3.fromRGB(255, 255, 255)
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		drawn.marker.Visible = true
		drawn.marker.Position = drawn.toUDim(root.Position.X, root.Position.Z)
	else
		drawn.marker.Visible = false
	end
end

---------------------------------------------------------------------------
-- Aktionen
---------------------------------------------------------------------------
local function goTo(index)
	local p = layoutOf(index)
	local character = player.Character
	if not p or not character then
		return
	end
	local front = frontDir(p)
	local pos = Vector3.new(p.gateX, 4, p.gateZ) + front * 8
	streamAround(pos)
	character:PivotTo(CFrame.lookAt(pos, pos - front))
end
LandController.GoTo = goTo

local function endLook()
	if not lookState then
		return
	end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	if lookState.gui then
		lookState.gui:Destroy()
	end
	lookState = nil
	if mapPanel and not tour then
		mapPanel.Visible = true
	end
end

-- Kamera fliegt über das Grundstück (Spielfigur bleibt, wo sie ist)
local function lookAt(index)
	local p = layoutOf(index)
	if not p then
		return
	end
	endLook()
	local camera = workspace.CurrentCamera
	local center = plotCenter(p)
	local shape = PlotShapes.Get(p.tier)
	local size = math.max(shape.w, shape.d) * CELL
	local front = frontDir(p)
	local eye = center + front * (size * 0.95) + Vector3.new(0, size * 0.7, 0)
	streamAround(center)
	lookState = {}
	if mapPanel then
		mapPanel.Visible = false
	end
	camera.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(camera, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(eye, center) }):Play()
	local gui = UI.Create("ScreenGui", { Name = "LandLook", ResetOnSpawn = false, Parent = player:WaitForChild("PlayerGui") })
	UI.Create("UIScale", { Scale = math.clamp(math.min(camera.ViewportSize.X / 1190, camera.ViewportSize.Y / 650), 0.6, 1.25), Parent = gui })
	lookState.gui = gui
	UI.Button({ Parent = gui, Text = "⬅ " .. State.T("close"), Size = UDim2.new(0, 220, 0, 60), Position = UDim2.new(0.5, 0, 1, -20), AnchorPoint = Vector2.new(0.5, 1), Color = UI.Colors.purple }, function()
		endLook()
	end)
end

local renderInfo -- unten

local function claim(index, keep)
	local result = Remotes.Get("ClaimPlot"):InvokeServer(index, keep ~= false)
	if type(result) ~= "table" then
		return
	end
	if result.ok then
		LandController.CloseMap()
		LandController.EndTour()
		return
	end
	if result.needBuy then
		selected = index
		if renderInfo then
			renderInfo()
		end
		return
	end
	if result.message then
		UI.Toast(State.T(result.message), UI.Colors.red)
	end
end

local function buy(index, tier, method, keep)
	local result = Remotes.Get("BuyPlotTier"):InvokeServer(tier, method, index, keep ~= false)
	if type(result) == "table" and not result.ok and result.message then
		UI.Toast(State.T(result.message), UI.Colors.red)
	elseif type(result) == "table" and result.ok and method == "coins" then
		LandController.CloseMap()
		LandController.EndTour()
	end
end

-- Hilfen für einfache Ansichten im Info-Rahmen (Frage, Liste)
local function simpleView(frame)
	frame:ClearAllChildren()
	UI.Create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = frame })
	local order = 0
	local view = {}
	function view.text(t, height, color, size)
		order = order + 1
		local l = UI.Label({ Text = t, Size = UDim2.new(1, -10, 0, height), TextColor3 = color or UI.Colors.text, LayoutOrder = order, Parent = frame, MaxTextSize = size or 22 })
		l.TextWrapped = true
		return l
	end
	function view.btn(t, color, fn, textColor, height)
		order = order + 1
		return UI.Button({ Parent = frame, Text = t, Size = UDim2.new(1, -10, 0, height or 50), Color = color, TextColor = textColor, LayoutOrder = order, MaxTextSize = 22 }, fn)
	end
	function view.row(height)
		order = order + 1
		return UI.Create("Frame", { Size = UDim2.new(1, -10, 0, height), BackgroundTransparency = 1, LayoutOrder = order, Parent = frame })
	end
	return view
end

local function savedParks()
	return type(State.data.savedParks) == "table" and State.data.savedParks or {}
end

-- Vor Umzug/Kauf fragen: Park mitnehmen? (Ja = mitnehmen, Nein = Park speichern und neu anfangen)
local function askKeep(frame, onAnswer, onBack)
	local v = simpleView(frame)
	v.text("🚚 " .. State.T("land_ask_title"), 34, UI.Colors.purple, 26)
	v.text(State.T("land_ask_text"), 70, UI.Colors.text, 19)
	v.btn("✅ " .. State.T("land_ask_yes"), UI.Colors.green, function()
		onAnswer(true)
	end, nil, 56)
	v.text(State.T("land_ask_yes_info"), 40, UI.Colors.muted, 16)
	if #savedParks() >= Config.MAX_SAVED_PARKS then
		v.text("💾 " .. State.T("land_saved_full", Config.MAX_SAVED_PARKS), 58, UI.Colors.red, 16)
	else
		v.btn("🆕 " .. State.T("land_ask_no"), UI.Colors.orange, function()
			onAnswer(false)
		end, nil, 56)
		v.text(State.T("land_ask_no_info"), 58, UI.Colors.muted, 16)
	end
	v.btn("⬅ " .. State.T("land_back"), UI.Colors.grey, onBack, UI.Colors.text)
end

local function dateText(t)
	if type(t) ~= "number" or t <= 0 then
		return ""
	end
	return os.date("%d.%m.%Y", t)
end

local showSaved -- unten

-- Liste der gespeicherten Parks (laden / löschen)
showSaved = function(frame, onBack)
	local v = simpleView(frame)
	v.text("💾 " .. State.T("land_saved_title"), 34, UI.Colors.purple, 26)
	local list = savedParks()
	if #list == 0 then
		v.text(State.T("land_saved_empty"), 60, UI.Colors.muted, 18)
	end
	if myPlotIndex() == 0 and #list > 0 then
		v.text(State.T("land_saved_need_plot"), 50, UI.Colors.muted, 16)
	end
	for _, entry in ipairs(list) do
		local tierInfo = Config.PlotTiers[entry.tier] or Config.PlotTiers.S
		local name = (entry.name ~= nil and entry.name ~= "") and entry.name or State.T("land_saved_unnamed")
		v.text(("%s %s"):format(tierInfo.icon, name), 30, UI.Colors.text, 22)
		v.text(State.T("land_saved_info", tierName(entry.tier), entry.count, dateText(entry.savedAt)), 26, UI.Colors.muted, 16)
		local row = v.row(50)
		local load = UI.Button({ Parent = row, Text = "📥 " .. State.T("land_saved_load"), Size = UDim2.new(0.68, -4, 1, 0), Color = UI.Colors.green, MaxTextSize = 20 }, function()
			if myPlotIndex() == 0 then
				UI.Toast(State.T("msg_choose_plot"), UI.Colors.red)
				return
			end
			local result = Remotes.Get("SavedPark"):InvokeServer("load", entry.id, false)
			if type(result) ~= "table" then
				return
			end
			if result.ok then
				onBack()
			elseif result.missing then
				-- Nicht alles passt: nachfragen
				local c = simpleView(frame)
				c.text("📦 " .. State.T("land_saved_space_title"), 34, UI.Colors.orange, 24)
				c.text(State.T("land_saved_space", result.missing, result.total), 90, UI.Colors.text, 18)
				c.btn(State.T("land_saved_force"), UI.Colors.orange, function()
					Remotes.Get("SavedPark"):InvokeServer("load", entry.id, true)
					onBack()
				end)
				c.btn("⬅ " .. State.T("land_back"), UI.Colors.grey, function()
					showSaved(frame, onBack)
				end, UI.Colors.text)
			elseif result.message then
				UI.Toast(State.T(result.message), UI.Colors.red)
			end
		end)
		load.LayoutOrder = 1
		UI.Button({ Parent = row, Text = "🗑️", Size = UDim2.new(0.32, -4, 1, 0), Position = UDim2.new(0.68, 4, 0, 0), Color = UI.Colors.red, MaxTextSize = 22 }, function()
			local c = simpleView(frame)
			c.text("🗑️ " .. State.T("land_saved_delete_title"), 34, UI.Colors.red, 24)
			c.text(State.T("land_saved_delete_text", name), 70, UI.Colors.text, 18)
			c.btn(State.T("land_saved_delete_yes"), UI.Colors.red, function()
				Remotes.Get("SavedPark"):InvokeServer("delete", entry.id)
				task.wait(0.3)
				showSaved(frame, onBack)
			end)
			c.btn("⬅ " .. State.T("land_back"), UI.Colors.grey, function()
				showSaved(frame, onBack)
			end, UI.Colors.text)
		end)
	end
	v.btn("⬅ " .. State.T("land_back"), UI.Colors.grey, onBack, UI.Colors.text)
end

-- Knöpfe/Text zu einem Grundstück in einen Rahmen (Karte und Tour benutzen das)
local fillPlotInfo
fillPlotInfo = function(frame, index, extraButtons)
	frame:ClearAllChildren()
	local p = layoutOf(index)
	if not p then
		return
	end
	local create = UI.Create
	create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = frame })
	local st = statusOf(index)
	local order = 0
	local function nextOrder()
		order = order + 1
		return order
	end
	local function text(t, height, color, size)
		local l = UI.Label({ Text = t, Size = UDim2.new(1, -10, 0, height), TextColor3 = color or UI.Colors.text, LayoutOrder = nextOrder(), Parent = frame, MaxTextSize = size or 22 })
		l.TextWrapped = true
		return l
	end
	local function btn(t, color, fn, textColor)
		return UI.Button({ Parent = frame, Text = t, Size = UDim2.new(1, -10, 0, 50), Color = color, TextColor = textColor, LayoutOrder = nextOrder(), MaxTextSize = 22 }, fn)
	end
	text(("%s %d · %s"):format(Config.PlotTiers[p.tier].icon, index, tierName(p.tier)), 34, UI.Colors.purple, 26)
	text(tierDesc(p.tier), 26, UI.Colors.muted, 20)
	-- Sitzt man gerade am Steuer: mit dem Auto hinfahren
	local car = Controllers and Controllers.Car
	if car and car.IsDriving() then
		btn("🚗 " .. State.T("car_drive_here"), UI.Colors.blue, function()
			LandController.CloseMap()
			car.DriveTo(index)
		end)
	end
	local mine = myPlotIndex()
	local function back()
		fillPlotInfo(frame, index, extraButtons)
	end
	if index == mine then
		text("⭐ " .. State.T("land_yours"), 30, UI.Colors.blue)
		btn(State.T("land_go"), UI.Colors.green, function()
			LandController.CloseMap()
			goTo(index)
		end)
		if #savedParks() > 0 then
			btn("💾 " .. State.T("land_saved_button", #savedParks()), UI.Colors.blue, function()
				showSaved(frame, back)
			end)
		end
	elseif st.owner ~= 0 then
		text(State.T("land_owner", st.name), 30)
		if st.park ~= "" then
			text("🎡 " .. st.park, 26, UI.Colors.muted, 20)
		end
		btn(State.T("land_go"), UI.Colors.green, function()
			LandController.CloseMap()
			goTo(index)
		end)
	else
		text("✅ " .. State.T("land_free"), 30, UI.Colors.green)
		local owned = PlotShapes.Rank(p.tier) <= PlotShapes.Rank(maxTier())
		if owned then
			if mine == 0 then
				btn(State.T("land_claim"), UI.Colors.pink, function()
					claim(index)
				end)
			else
				local current = State.data.plotTier or "S"
				local info = State.T("land_move_info")
				if PlotShapes.Rank(p.tier) < PlotShapes.Rank(current) then
					info = State.T("land_move_smaller")
				end
				text(info, 54, UI.Colors.text, 17)
				btn(State.T("land_move"), UI.Colors.pink, function()
					askKeep(frame, function(keep)
						claim(index, keep)
					end, back)
				end)
			end
		else
			local tierInfo = Config.PlotTiers[p.tier]
			text(State.T("land_need_buy"), 46, UI.Colors.text, 18)
			-- Hat der Spieler schon einen Park, kommt vor dem Kauf die Frage "Park mitnehmen?"
			local function purchase(method)
				if mine == 0 then
					buy(index, p.tier, method, true)
				else
					askKeep(frame, function(keep)
						buy(index, p.tier, method, keep)
					end, back)
				end
			end
			btn(State.T("land_buy_coins", State.Num(tierInfo.coins)), UI.Colors.orange, function()
				purchase("coins")
			end)
			btn("⚡ " .. State.T("land_buy_robux", tierInfo.robux), UI.Colors.green, function()
				purchase("robux")
			end)
		end
		btn(State.T("land_look"), UI.Colors.blue, function()
			lookAt(index)
		end)
		btn(State.T("land_go"), UI.Colors.grey, function()
			LandController.CloseMap()
			goTo(index)
		end, UI.Colors.text)
	end
	for _, extra in ipairs(extraButtons or {}) do
		btn(extra.text, extra.color, extra.fn, extra.textColor)
	end
end

---------------------------------------------------------------------------
-- Karten-Fenster
---------------------------------------------------------------------------
renderInfo = function()
	if not infoFrame then
		return
	end
	if selected then
		fillPlotInfo(infoFrame, selected)
	else
		infoFrame:ClearAllChildren()
		UI.Create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = infoFrame })
		local l = UI.Label({ Text = State.T("land_welcome_text"), Size = UDim2.new(1, -10, 0, 170), LayoutOrder = 1, Parent = infoFrame, MaxTextSize = 20 })
		l.TextWrapped = true
		-- Legende
		for i, entry in ipairs({
			{ TIER_COLORS.S, tierName("S") },
			{ TIER_COLORS.L, tierName("L") },
			{ TIER_COLORS.XL, tierName("XL") },
			{ TAKEN_COLOR, "👤" },
			{ MINE_COLOR, "⭐ " .. State.T("land_yours") },
		}) do
			local row = UI.Create("Frame", { Size = UDim2.new(1, -10, 0, 26), BackgroundTransparency = 1, LayoutOrder = 1 + i, Parent = infoFrame })
			UI.Create("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(4, 2), BackgroundColor3 = entry[1], Parent = row }, { UI.Corner(6) })
			UI.Label({ Text = entry[2], Size = UDim2.new(1, -36, 1, 0), Position = UDim2.fromOffset(34, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = row, MaxTextSize = 18 })
		end
		if #savedParks() > 0 then
			local b = UI.Button({ Parent = infoFrame, Text = "💾 " .. State.T("land_saved_button", #savedParks()), Size = UDim2.new(1, -10, 0, 50), Color = UI.Colors.blue, LayoutOrder = 20, MaxTextSize = 20 }, function()
				showSaved(infoFrame, renderInfo)
			end)
			b.LayoutOrder = 20
		end
	end
	refreshMapColors(mapDrawn, selected)
end

local function buildMapPanel()
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("ParkUI")
	mapPanel = UI.Panel({ Name = "LandMap", Size = UDim2.new(0, 900, 0, 600), Visible = false, Parent = gui })
	mapPanel.ZIndex = 20
	mapTitle = UI.Label({ Size = UDim2.new(1, -80, 0, 40), Position = UDim2.new(0, 16, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, Parent = mapPanel, MaxTextSize = 28 })
	UI.Button({ Parent = mapPanel, Text = "✖", Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(1, -10, 0, 8), AnchorPoint = Vector2.new(1, 0), Color = UI.Colors.red }, function()
		LandController.CloseMap()
	end)
	mapHolder = UI.Create("Frame", {
		Name = "Map",
		Size = UDim2.new(0, 530, 0, 530),
		Position = UDim2.new(0, 16, 0, 56),
		BackgroundColor3 = Color3.fromRGB(140, 130, 120),
		ClipsDescendants = true,
		Parent = mapPanel,
	}, { UI.Corner(16) })
	infoFrame = UI.Create("ScrollingFrame", {
		Name = "Info",
		Size = UDim2.new(0, 330, 0, 400),
		Position = UDim2.new(1, -16, 0, 56),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		BorderSizePixel = 0,
		Parent = mapPanel,
	})
	quickButton = UI.Button({ Parent = mapPanel, Text = "", Size = UDim2.new(0, 330, 0, 54), Position = UDim2.new(1, -16, 1, -76), AnchorPoint = Vector2.new(1, 1), Color = UI.Colors.pink }, function()
		claim(0)
	end)
	UI.Button({ Parent = mapPanel, Text = "🚌 " .. State.T("land_tour"), Size = UDim2.new(0, 330, 0, 50), Position = UDim2.new(1, -16, 1, -16), AnchorPoint = Vector2.new(1, 1), Color = UI.Colors.yellow, TextColor = UI.Colors.text }, function()
		LandController.CloseMap()
		LandController.StartTour()
	end)
	mapDrawn = drawMap(mapHolder, true, function(index)
		selected = index
		renderInfo()
	end)
end

function LandController.OpenMap(index)
	if not mapPanel then
		return
	end
	if tour then
		return
	end
	selected = index
	mapTitle.Text = State.T("land_map_title") .. " · " .. freeCount() .. "× " .. State.T("land_free")
	quickButton.Visible = myPlotIndex() == 0
	quickButton.Text = State.T("land_quick")
	mapPanel.Visible = true
	renderInfo()
end

function LandController.CloseMap()
	if mapPanel then
		mapPanel.Visible = false
	end
end

function LandController.OpenWelcome()
	LandController.OpenMap(nil)
end

---------------------------------------------------------------------------
-- Tafel am Platz
---------------------------------------------------------------------------
local function setupBoard()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 30)
		local plaza = world and world:WaitForChild("Plaza", 30)
		local board = plaza and plaza:WaitForChild("MapBoard", 30)
		local screen = board and board:WaitForChild("Screen", 30)
		if not screen then
			return
		end
		local surface = UI.Create("SurfaceGui", {
			Name = "MapGui",
			Face = Enum.NormalId.Front,
			SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
			PixelsPerStud = 40,
			LightInfluence = 0.2,
			Parent = screen,
		})
		local bg = UI.Create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 245, 225), Parent = surface })
		local holder = UI.Create("Frame", { Size = UDim2.new(0.5, -10, 1, -20), Position = UDim2.new(0, 10, 0, 10), BackgroundColor3 = Color3.fromRGB(140, 130, 120), Parent = bg }, { UI.Corner(12) })
		UI.Create("UIAspectRatioConstraint", { AspectRatio = 1, Parent = holder })
		local title = UI.Label({ Size = UDim2.new(0.5, -20, 0.3, 0), Position = UDim2.new(0.5, 10, 0, 10), Parent = bg, MaxTextSize = 80 })
		local hint = UI.Label({ Size = UDim2.new(0.5, -20, 0.55, 0), Position = UDim2.new(0.5, 10, 0.35, 0), Parent = bg, MaxTextSize = 44 })
		hint.TextWrapped = true
		boardDrawn = drawMap(holder, false)
		boardDrawn.title = title
		boardDrawn.hint = hint
	end)
end

---------------------------------------------------------------------------
-- Erkundungstour
---------------------------------------------------------------------------
local TOUR_SPEED = 38

local function tourCard(text)
	if not tour then
		return
	end
	tour.label.Text = text
end

function LandController.EndTour()
	if not tour then
		return
	end
	local t = tour
	tour = nil
	if t.conn then
		t.conn:Disconnect()
	end
	if t.bus then
		t.bus:Destroy()
	end
	if t.gui then
		t.gui:Destroy()
	end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	controls(true)
end

function LandController.StartTour()
	if tour then
		return
	end
	endLook()
	LandController.CloseMap()
	local pts = {}
	for i, p in ipairs(WorldLayout.Tour) do
		pts[i] = Vector3.new(p[1], 0.05, p[2])
	end
	-- Strecke vorberechnen
	local dist = { 0 }
	for i = 2, #pts do
		dist[i] = dist[i - 1] + (pts[i] - pts[i - 1]).Magnitude
	end
	local stops = {}
	for _, s in ipairs(WorldLayout.TourStops) do
		table.insert(stops, { plot = s.plot, at = dist[s.point] })
	end
	table.sort(stops, function(a, b)
		return a.at < b.at
	end)

	local bus = WorldModels.Build("TourBus")
	for _, d in ipairs(bus:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.Anchored = true
		end
	end
	bus.Parent = workspace

	local camera = workspace.CurrentCamera
	local gui = UI.Create("ScreenGui", { Name = "LandTour", ResetOnSpawn = false, Parent = player:WaitForChild("PlayerGui") })
	UI.Create("UIScale", { Scale = math.clamp(math.min(camera.ViewportSize.X / 1190, camera.ViewportSize.Y / 650), 0.6, 1.25), Parent = gui })
	local top = UI.Panel({ Name = "TourBar", Size = UDim2.new(0, 620, 0, 64), Position = UDim2.new(0.5, 0, 0, 70), AnchorPoint = Vector2.new(0.5, 0), Parent = gui })
	local label = UI.Label({ Text = "🚌 " .. State.T("land_tour_hint"), Size = UDim2.new(1, -200, 1, -10), Position = UDim2.new(0, 14, 0, 5), TextXAlignment = Enum.TextXAlignment.Left, Parent = top, MaxTextSize = 22 })
	UI.Button({ Parent = top, Text = State.T("land_tour_end"), Size = UDim2.new(0, 176, 1, -12), Position = UDim2.new(1, -6, 0, 6), AnchorPoint = Vector2.new(1, 0), Color = UI.Colors.red, MaxTextSize = 20 }, function()
		LandController.EndTour()
	end)
	local card = UI.Panel({ Name = "TourCard", Size = UDim2.new(0, 340, 0, 470), Position = UDim2.new(1, -14, 0.55, 0), AnchorPoint = Vector2.new(1, 0.5), Visible = false, Parent = gui })
	local cardInner = UI.Create("ScrollingFrame", {
		Size = UDim2.new(1, -16, 1, -16),
		Position = UDim2.new(0, 8, 0, 8),
		BackgroundTransparency = 1,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		BorderSizePixel = 0,
		Parent = card,
	})

	tour = {
		bus = bus,
		gui = gui,
		label = label,
		card = card,
		s = 0,
		speed = 0,
		stopIndex = 1,
		waiting = false,
		lastStream = 0,
	}
	controls(false)
	camera.CameraType = Enum.CameraType.Scriptable

	local seg = 1
	local function sample(s)
		s = math.clamp(s, 0, dist[#dist])
		while seg < #pts - 1 and dist[seg + 1] < s do
			seg = seg + 1
		end
		while seg > 1 and dist[seg] > s do
			seg = seg - 1
		end
		local a, b = pts[seg], pts[seg + 1]
		local len = dist[seg + 1] - dist[seg]
		local t = len > 0 and (s - dist[seg]) / len or 0
		return a:Lerp(b, t)
	end

	local camCF = nil
	local heading = (pts[2] - pts[1]).Unit
	tour.conn = RunService.RenderStepped:Connect(function(dt)
		if not tour then
			return
		end
		dt = math.min(dt, 0.1)
		local total = dist[#dist]
		-- nächster Halt an einem freien Grundstück
		local nextStop = nil
		while tour.stopIndex <= #stops do
			local s = stops[tour.stopIndex]
			if statusOf(s.plot).owner ~= 0 or s.at < tour.s - 1 then
				tour.stopIndex = tour.stopIndex + 1
			else
				nextStop = s
				break
			end
		end
		if not tour.waiting then
			local target = TOUR_SPEED
			if nextStop then
				local remaining = nextStop.at - tour.s
				target = math.min(TOUR_SPEED, math.max(4, remaining * 0.9))
				if remaining <= 0.6 then
					tour.waiting = true
					tour.speed = 0
					tour.waitPlot = nextStop.plot
					card.Visible = true
					tourCard("🚏 " .. State.T("land_tour_stop", nextStop.plot))
					fillPlotInfo(cardInner, nextStop.plot, {
						{ text = State.T("land_tour_next"), color = UI.Colors.yellow, textColor = UI.Colors.text, fn = function()
							if tour then
								tour.waiting = false
								tour.waitPlot = nil
								tour.stopIndex = tour.stopIndex + 1
								card.Visible = false
								tourCard("🚌 " .. State.T("land_tour_hint"))
							end
						end },
					})
				end
			end
			tour.speed = tour.speed + (target - tour.speed) * math.min(1, dt * 2)
			tour.s = tour.s + tour.speed * dt
			if tour.s >= total then
				LandController.EndTour()
				return
			end
		end
		local pos = sample(tour.s)
		local ahead = sample(tour.s + 6)
		local dir = ahead - pos
		if dir.Magnitude > 0.01 then
			heading = heading:Lerp(dir.Unit, math.min(1, dt * 6))
		end
		local busCF = CFrame.lookAt(pos, pos + heading)
		bus:PivotTo(busCF)
		-- Kamera: hinter dem Bus, an Haltestellen Blick aufs Grundstück
		local desired
		if tour.waiting and tour.waitPlot then
			local p = layoutOf(tour.waitPlot)
			local center = plotCenter(p)
			local away = (pos - center)
			away = Vector3.new(away.X, 0, away.Z).Unit
			local eye = pos + away * 30 + Vector3.new(0, 70, 0)
			desired = CFrame.lookAt(eye, center)
		else
			desired = busCF * CFrame.new(0, 20, 38)
			desired = CFrame.lookAt(desired.Position, (busCF * CFrame.new(0, 6, -24)).Position)
		end
		camCF = camCF and camCF:Lerp(desired, math.min(1, dt * 2.5)) or desired
		camera.CFrame = camCF
		if os.clock() - tour.lastStream > 2 then
			tour.lastStream = os.clock()
			streamAround(pos)
		end
	end)
end

---------------------------------------------------------------------------
function LandController.Init(controllers)
	Controllers = controllers
	UI = controllers.UI
	buildMapPanel()
	setupBoard()

	-- 🗺️-Knopf in der rechten Spalte
	local gui = player.PlayerGui:WaitForChild("ParkUI")
	local column = gui:FindFirstChild("MainButtons")
	if column then
		column.Size = UDim2.new(column.Size.X.Scale, column.Size.X.Offset, 0, 7 * 62)
		local mapButton = UI.Button({ Parent = column, Text = "🗺️ " .. State.T("land_map"), Size = UDim2.new(1, 0, 0, 54), Color = UI.Colors.green, LayoutOrder = 4 }, function()
			if mapPanel.Visible then
				LandController.CloseMap()
			else
				LandController.OpenMap(myPlotIndex() ~= 0 and myPlotIndex() or nil)
			end
		end)
		State.Changed:Connect(function()
			mapButton.Text = "🗺️ " .. State.T("land_map")
		end)
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "PlotPrompt" then
			LandController.OpenMap(prompt:GetAttribute("PlotIndex"))
		elseif prompt.Name == "TourPrompt" then
			LandController.StartTour()
		elseif prompt.Name == "MapPrompt" then
			LandController.OpenMap(nil)
		end
	end)

	-- Karte und Tafel regelmäßig auffrischen (Besitzer wechseln, Spieler-Punkt)
	task.spawn(function()
		while true do
			if mapPanel.Visible then
				refreshMapColors(mapDrawn, selected)
			end
			if boardDrawn then
				refreshMapColors(boardDrawn, nil)
				boardDrawn.title.Text = State.T("land_map_title")
				boardDrawn.hint.Text = freeCount() .. "× " .. State.T("land_free") .. "\n🚌 " .. State.T("land_tour") .. "\n🗺️ " .. State.T("land_map")
			end
			task.wait(1)
		end
	end)
	-- Infos in der Karte aktuell halten, wenn sich Besitzer ändern
	local folder = ReplicatedStorage:WaitForChild("PlotStatus", 30)
	if folder then
		for _, s in ipairs(folder:GetChildren()) do
			s:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
				if mapPanel.Visible then
					renderInfo()
				end
			end)
		end
	end
	State.Changed:Connect(function()
		if mapPanel.Visible then
			quickButton.Visible = myPlotIndex() == 0
		end
	end)
	player.CharacterAdded:Connect(function()
		LandController.EndTour()
		endLook()
	end)
end

return LandController
