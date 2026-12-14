--[[
	Benutzeroberfläche (komplett per Code gebaut, Mobile-first, DE/EN):
	HUD oben, Hauptknöpfe rechts, Baumenü unten, Verwalten-, Besuchen- und Offline-Fenster.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)
local Audio = require(Shared.Audio)

local State = require(script.Parent.State)

local UI = {}

local player = Players.LocalPlayer
local Controllers

local COLORS = {
	bg = Color3.fromRGB(255, 255, 255),
	panel = Color3.fromRGB(255, 248, 235),
	text = Color3.fromRGB(60, 50, 80),
	muted = Color3.fromRGB(140, 130, 150),
	pink = Color3.fromRGB(255, 110, 170),
	purple = Color3.fromRGB(150, 95, 230),
	blue = Color3.fromRGB(70, 150, 245),
	green = Color3.fromRGB(80, 200, 110),
	yellow = Color3.fromRGB(255, 205, 60),
	orange = Color3.fromRGB(255, 150, 60),
	red = Color3.fromRGB(240, 80, 80),
	grey = Color3.fromRGB(190, 190, 200),
}
UI.Colors = COLORS

local FONT = Enum.Font.FredokaOne

local textBindings = {} -- Liste von Funktionen, die Texte bei Sprachwechsel neu setzen

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------
local function create(className, props, children)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end
UI.Create = create

local function corner(radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius or 14) })
end

local function stroke(color, thickness)
	return create("UIStroke", {
		Color = color or Color3.fromRGB(255, 255, 255),
		Thickness = thickness or 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function bindText(label, fn)
	local function refresh()
		label.Text = fn()
	end
	refresh()
	table.insert(textBindings, refresh)
	return refresh
end

local function label(props)
	local defaults = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextColor3 = COLORS.text,
		TextScaled = true,
		Text = "",
	}
	for k, v in pairs(props) do
		if k ~= "MaxTextSize" then
			defaults[k] = v
		end
	end
	local l = create("TextLabel", defaults)
	create("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize or 28, Parent = l })
	return l
end

local function button(props, onClick)
	local color = props.Color or COLORS.blue
	local b = create("TextButton", {
		Name = props.Name or "Button",
		Size = props.Size or UDim2.new(0, 120, 0, 50),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.new(),
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Font = FONT,
		Text = props.Text or "",
		TextColor3 = props.TextColor or Color3.fromRGB(255, 255, 255),
		TextScaled = true,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	}, { corner(props.Radius or 14), stroke(Color3.fromRGB(255, 255, 255), 2) })
	create("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize or 24, Parent = b })
	create("UIPadding", {
		PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4),
		Parent = b,
	})
	if onClick then
		b.Activated:Connect(function()
			-- kleiner "Squish"-Effekt
			local size = b.Size
			local tween = TweenService:Create(b, TweenInfo.new(0.06), {
				Size = UDim2.new(size.X.Scale * 0.95, size.X.Offset * 0.95, size.Y.Scale * 0.95, size.Y.Offset * 0.95),
			})
			tween:Play()
			tween.Completed:Wait()
			TweenService:Create(b, TweenInfo.new(0.08), { Size = size }):Play()
			onClick()
		end)
	end
	return b
end
UI.Button = button

local function panel(props)
	return create("Frame", {
		Name = props.Name or "Panel",
		Size = props.Size,
		Position = props.Position or UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5),
		BackgroundColor3 = props.Color or COLORS.panel,
		Visible = props.Visible ~= false,
		Parent = props.Parent,
	}, { corner(18), stroke(props.StrokeColor or COLORS.purple, 4) })
end
UI.Panel = panel
UI.Label = label
UI.Corner = corner
UI.Stroke = stroke

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------
local gui, scale
local hud = {}
local buildPanel, buildList
local arrowLeft, arrowRight, updateArrows
local buildHud = {}
local managePanel, manageModel
local visitPanel
local banner = {}
local toastHolder
local offlinePanel
local rideHud
local rideGoButton

local function updateScale()
	local camera = workspace.CurrentCamera
	local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(size.X / 1190, size.Y / 650), 0.6, 1.25)
end

local function buildHud_()
	local bar = create("Frame", {
		Name = "TopBar",
		Size = UDim2.new(0, 640, 0, 52),
		Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	-- Zweizeilige Anzeige: oben kleine Beschriftung, unten der Wert
	local function pill(order, icon, captionKey, color, width)
		local frame = create("Frame", {
			Size = UDim2.new(0, width, 1, 0),
			BackgroundColor3 = COLORS.bg,
			LayoutOrder = order,
			Parent = bar,
		}, { corner(18), stroke(color, 3) })
		label({ Text = icon, Size = UDim2.new(0, 34, 0, 34), Position = UDim2.new(0, 6, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), MaxTextSize = 30, Parent = frame })
		local caption = label({
			Size = UDim2.new(1, -48, 0, 16), Position = UDim2.new(0, 42, 0, 5),
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.muted, MaxTextSize = 14, Parent = frame,
		})
		bindText(caption, function()
			return State.T(captionKey)
		end)
		local value = label({
			Text = "0", Size = UDim2.new(1, -48, 0, 28), Position = UDim2.new(0, 42, 0, 21),
			TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 24, Parent = frame,
		})
		return value, frame
	end
	bar.Size = UDim2.new(0, 1180, 0, 58)
	local coinsFrame
	hud.coins, coinsFrame = pill(1, "🪙", "cap_coins", COLORS.yellow, 185)
	hud.coins.Size = UDim2.new(1, -92, 0, 28)
	button({
		Parent = coinsFrame, Text = "➕", Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -6, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5), Color = COLORS.green, Radius = 20, MaxTextSize = 22,
	}, function()
		UI.OpenShop("coins")
	end)
	-- laufender 2x-Boost unter der Coin-Anzeige
	hud.boost = create("TextButton", {
		Size = UDim2.new(1, -8, 0, 24), Position = UDim2.new(0, 4, 1, 6), BackgroundColor3 = COLORS.orange,
		Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 255, 255), Text = "", Visible = false, Parent = coinsFrame,
	}, { corner(12) })
	hud.boost.Activated:Connect(function()
		UI.OpenShop("boosts")
	end)
	task.spawn(function()
		while true do
			local left = State.BoostLeft()
			hud.boost.Visible = left > 0
			if left > 0 then
				hud.boost.Text = State.T("boost_left", string.format("%d:%02d", math.floor(left / 60), math.floor(left % 60)))
			end
			task.wait(1)
		end
	end)
	local specialFrame
	hud.special, specialFrame = pill(2, "💎", "cap_special", COLORS.blue, 165)
	hud.special.Size = UDim2.new(1, -92, 0, 28)
	button({
		Parent = specialFrame, Text = "➕", Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -6, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5), Color = COLORS.green, Radius = 20, MaxTextSize = 22,
	}, function()
		UI.OpenShop("special")
	end)
	hud.rep = pill(3, "🏅", "cap_rep", COLORS.orange, 120)
	hud.guests = pill(4, "👥", "cap_guests", COLORS.green, 110)
	hud.rating = pill(5, "🏆", "cap_rating", COLORS.pink, 115)
	local wellFrame
	hud.wellbeing, wellFrame = pill(6, "💚", "cap_wellbeing", COLORS.green, 130)
	hud.wellbeingFrame = wellFrame
	local wellTap = create("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", Parent = wellFrame })
	wellTap.Activated:Connect(function()
		UI.OpenWellbeing()
	end)
	hud.smileys = pill(7, "😊", "cap_smileys", COLORS.purple, 180)
	button({ Parent = bar, Text = "ℹ️", Size = UDim2.new(0, 52, 0, 52), Color = COLORS.purple, Radius = 26, LayoutOrder = 9, MaxTextSize = 26 }, function()
		UI.OpenHelp()
	end)
	-- Ton: alles an -> Musik aus -> alles aus
	local soundButton
	soundButton = button({ Parent = bar, Text = "🔊", Size = UDim2.new(0, 52, 0, 52), Color = COLORS.blue, Radius = 26, LayoutOrder = 10, MaxTextSize = 26 }, function()
		UI.OpenSound()
	end)

	-- Hauptknöpfe rechts (frei von Joystick und Sprungtaste)
	local column = create("Frame", {
		Name = "MainButtons",
		Size = UDim2.new(0, 150, 0, 6 * 62),
		Position = UDim2.new(1, -10, 0.45, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	hud.column = column
	local b1 = button({ Parent = column, Size = UDim2.new(1, 0, 0, 54), Color = COLORS.pink, LayoutOrder = 1 }, function()
		UI.ToggleBuildMenu()
	end)
	bindText(b1, function()
		return "🔨 " .. State.T("build")
	end)
	local b2 = button({ Parent = column, Size = UDim2.new(1, 0, 0, 54), Color = COLORS.blue, LayoutOrder = 2 }, function()
		UI.OpenVisit()
	end)
	bindText(b2, function()
		return "🧭 " .. State.T("visit")
	end)
	local b3 = button({ Parent = column, Size = UDim2.new(1, 0, 0, 54), Color = COLORS.green, LayoutOrder = 3 }, function()
		-- Noch kein Grundstück? Dann die Karte zum Aussuchen öffnen
		if (State.data.plotIndex or 0) == 0 and Controllers.Land then
			Controllers.Land.OpenMap()
			return
		end
		Remotes.Get("GoHome"):InvokeServer()
	end)
	bindText(b3, function()
		return "🏠 " .. State.T("home")
	end)
	local b6 = button({ Parent = column, Size = UDim2.new(1, 0, 0, 54), Color = COLORS.yellow, TextColor = COLORS.text, LayoutOrder = 3 }, function()
		UI.OpenMascots()
	end)
	bindText(b6, function()
		return "🧸 " .. State.T("mascots")
	end)
	local b4 = button({ Parent = column, Size = UDim2.new(1, 0, 0, 44), Color = COLORS.purple, LayoutOrder = 5 }, function()
		local newLang = (State.Lang() == "de") and "en" or "de"
		State.data.lang = newLang
		UI.RefreshTexts()
		Remotes.Get("SetLanguage"):InvokeServer(newLang)
	end)
	bindText(b4, function()
		return "🌐 " .. State.T("language")
	end)
	local b5 = button({ Parent = column, Size = UDim2.new(1, 0, 0, 54), Color = COLORS.orange, LayoutOrder = 0 }, function()
		UI.OpenShop("coins")
	end)
	bindText(b5, function()
		return "🛒 " .. State.T("shop_main")
	end)
end

local function formatSpecial(n)
	n = n or 0
	if n == math.floor(n) then
		return State.Num(n)
	end
	local text = string.format("%.1f", n)
	if State.Lang() == "de" then
		text = string.gsub(text, "%.", ",")
	end
	return text
end
UI.FormatSpecial = formatSpecial

local function updateHud()
	hud.coins.Text = State.Num(State.data.coins)
	hud.special.Text = formatSpecial(State.data.specialCoins)
	hud.rep.Text = State.Num(State.data.reputation)
	hud.guests.Text = tostring(State.data.guests or 0)
	hud.rating.Text = tostring(State.data.rating or 0) .. " %"
	local well = State.data.wellbeing or 100
	hud.wellbeing.Text = tostring(well) .. " %"
	local wellColor = (well >= 70) and COLORS.green or (well >= 40) and COLORS.orange or COLORS.red
	hud.wellbeing.TextColor3 = wellColor
	local wellStroke = hud.wellbeingFrame:FindFirstChildOfClass("UIStroke")
	if wellStroke then
		wellStroke.Color = wellColor
	end
	hud.smileys.Text = "😊 " .. (State.data.smileysGood or 0) .. "/100   😞 " .. (State.data.smileysBad or 0) .. "/100"
end

---------------------------------------------------------------------------
-- Toasts
---------------------------------------------------------------------------
function UI.Toast(text, color)
	if not toastHolder then
		return
	end
	Audio.Play2D((color == COLORS.red) and "ui_error" or "ui_toast")
	local t = create("Frame", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = color or COLORS.purple,
		BackgroundTransparency = 0.05,
		Parent = toastHolder,
	}, { corner(14) })
	local l = label({
		Text = text,
		Size = UDim2.new(1, -20, 1, -8),
		Position = UDim2.new(0, 10, 0, 4),
		TextColor3 = Color3.fromRGB(255, 255, 255),
		MaxTextSize = 22,
		Parent = t,
	})
	task.delay(3.5, function()
		TweenService:Create(t, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		task.wait(0.45)
		t:Destroy()
	end)
	-- maximal 4 gleichzeitig
	local children = {}
	for _, c in ipairs(toastHolder:GetChildren()) do
		if c:IsA("Frame") then
			table.insert(children, c)
		end
	end
	if #children > 4 then
		children[1]:Destroy()
	end
end

---------------------------------------------------------------------------
-- Baumenü: Ebene 1 = Hauptkategorien, Ebene 2 = Unterkategorien + Bauteile
---------------------------------------------------------------------------
local menuState = { level = 1, main = nil, sub = 1 }
local menuWidgets = {}

local function itemCost(itemId, def)
	if def.special and State.data.specials[itemId] and (State.data.specialPlacements[itemId] or 0) == 0 then
		return 0
	end
	return def.cost
end
UI.ItemCost = itemCost

local function clearChildren(frame)
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function itemCard(itemId, order)
	local lang = State.Lang()
	local def = Catalog.Get(itemId)
	local locked = not State.LevelOk(itemId, def)
	local robuxUnlocked = def.rep > State.data.reputation and not locked
	local needsPurchase = def.special and not State.data.specials[itemId]
	local cost = itemCost(itemId, def)
	local affordable = State.data.coins >= cost
	local card = create("TextButton", {
		Name = itemId,
		Size = UDim2.new(0, 150, 1, -8),
		BackgroundColor3 = locked and Color3.fromRGB(225, 225, 230) or COLORS.bg,
		AutoButtonColor = not locked,
		Text = "",
		LayoutOrder = order,
		Parent = buildList,
	}, { corner(16), stroke(def.special and COLORS.orange or COLORS.purple, 3) })
	label({ Text = def.icon, Size = UDim2.new(1, 0, 0, 44), Position = UDim2.new(0, 0, 0, 4), MaxTextSize = 40, Parent = card })
	label({ Text = Catalog.Name(itemId, lang), Size = UDim2.new(1, -8, 0, 22), Position = UDim2.new(0, 4, 0, 50), MaxTextSize = 17, Parent = card })
	-- Preiszeile immer mit Währung
	local priceText, priceColor
	if needsPurchase then
		priceText, priceColor = "💳 " .. def.robux .. " Robux", COLORS.orange
	elseif cost == 0 and def.special then
		priceText, priceColor = State.T("free_place"), COLORS.green
	else
		priceText = "🪙 " .. State.Num(cost)
		priceColor = affordable and COLORS.text or COLORS.red
	end
	-- Zeile 1: Preis in Park-Coins
	label({ Text = State.T("cost") .. ": " .. priceText, Size = UDim2.new(1, -8, 0, 20), Position = UDim2.new(0, 4, 0, 74), MaxTextSize = 17, TextColor3 = priceColor, Parent = card })
	-- Zeile 2: benötigtes Park-Level
	label({
		Text = robuxUnlocked and State.T("unlocked_tag") or ((def.rep > 0) and State.T("level_req", def.rep) or "🏅 –"),
		Size = UDim2.new(1, -8, 0, 18), Position = UDim2.new(0, 4, 0, 96), MaxTextSize = 15,
		TextColor3 = locked and COLORS.red or COLORS.green, Parent = card,
	})
	label({
		Text = "⏱ " .. Localization.ShortDuration(def.buildTime, lang),
		Size = UDim2.new(1, -8, 0, 16), Position = UDim2.new(0, 4, 0, 116), MaxTextSize = 14, TextColor3 = COLORS.muted, Parent = card,
	})
	-- Grund, warum es gerade nicht geht
	local reason = nil
	if locked then
		reason = State.T("reason_level", def.rep, State.Num(State.data.reputation))
	elseif not needsPurchase and not affordable then
		reason = State.T("reason_coins", State.Num(cost - State.data.coins))
	end
	if reason then
		local badge = create("Frame", {
			Size = UDim2.new(1, -10, 0, 34), Position = UDim2.new(0, 5, 1, -86),
			BackgroundColor3 = locked and COLORS.orange or COLORS.red, Parent = card,
		}, { corner(10) })
		label({ Text = reason, Size = UDim2.new(1, -8, 1, -4), Position = UDim2.new(0, 4, 0, 2), TextWrapped = true, TextColor3 = Color3.fromRGB(255, 255, 255), MaxTextSize = 14, Parent = badge })
		-- Direkt mit Robux lösen: Level überspringen oder fehlende Coins kaufen
		if locked then
			local u = Config.UnlockProductFor(def.rep)
			button({
				Parent = card, Text = State.T("unlock_btn", u.robux), Size = UDim2.new(1, -10, 0, 40),
				Position = UDim2.new(0, 5, 1, -46), Color = COLORS.green, MaxTextSize = 16, Radius = 12,
			}, function()
				task.spawn(function()
					Remotes.Get("BuyUnlock"):InvokeServer(itemId)
				end)
			end)
		else
			local packIndex, pack = Config.CoinPackFor(cost - State.data.coins)
			button({
				Parent = card, Text = State.T("buy_coins_btn", State.Num(pack.amount), pack.robux), Size = UDim2.new(1, -10, 0, 40),
				Position = UDim2.new(0, 5, 1, -46), Color = COLORS.green, MaxTextSize = 16, Radius = 12,
			}, function()
				task.spawn(function()
					Remotes.Get("BuyCoins"):InvokeServer(packIndex)
				end)
			end)
		end
	end
	card.Activated:Connect(function()
		if locked then
			UI.Toast(State.T("msg_needs_rep", def.rep), COLORS.red)
			return
		end
		if not needsPurchase and not affordable then
			UI.Toast(State.T("reason_coins", State.Num(cost - State.data.coins)), COLORS.red)
			return
		end
		if needsPurchase then
			task.spawn(function()
				Remotes.Get("BuySpecial"):InvokeServer(itemId)
			end)
			return
		end
		UI.CloseBuildMenu()
		Controllers.BuildController.Enter(itemId)
	end)
end

local function renderMenu()
	if not buildPanel then
		return
	end
	local level2 = menuState.level == 2 and menuState.main ~= nil
	menuWidgets.back.Visible = level2
	menuWidgets.level1.Visible = not level2
	menuWidgets.level2.Visible = level2
	if not level2 then
		menuWidgets.crumb.Text = "🔨 " .. State.T("build_root")
		clearChildren(menuWidgets.level1)
		for i, main in ipairs(Catalog.Menu) do
			local tile = button({
				Parent = menuWidgets.level1, Size = UDim2.new(0, 130, 1, 0), Color = COLORS.bg, TextColor = COLORS.text,
				LayoutOrder = i, Radius = 18,
			}, function()
				menuState.level = 2
				menuState.main = main
				menuState.sub = 1
				buildList.CanvasPosition = Vector2.new(0, 0)
				renderMenu()
			end)
			tile:FindFirstChildOfClass("UIStroke").Color = COLORS.purple
			tile:FindFirstChildOfClass("UIStroke").Thickness = 3
			label({ Text = main.icon, Size = UDim2.new(1, 0, 0.55, 0), MaxTextSize = 56, Parent = tile })
			label({ Text = State.T("menu_" .. main.id), Size = UDim2.new(1, -8, 0.35, 0), Position = UDim2.new(0, 4, 0.6, 0), MaxTextSize = 20, TextWrapped = true, Parent = tile })
		end
		-- Abreißen als eigene Kachel ganz rechts
		local demolish = button({
			Parent = menuWidgets.level1, Size = UDim2.new(0, 130, 1, 0), Color = COLORS.orange, LayoutOrder = 99, Radius = 18,
		}, function()
			UI.CloseBuildMenu()
			Controllers.BuildController.EnterDemolish()
		end)
		label({ Text = "🗑", Size = UDim2.new(1, 0, 0.55, 0), MaxTextSize = 56, Parent = demolish })
		label({ Text = State.T("menu_demolish"), Size = UDim2.new(1, -8, 0.35, 0), Position = UDim2.new(0, 4, 0.6, 0), MaxTextSize = 20, TextColor3 = Color3.fromRGB(255, 255, 255), Parent = demolish })
		return
	end
	local main = menuState.main
	local sub = main.subs[menuState.sub] or main.subs[1]
	menuWidgets.crumb.Text = "🔨 " .. State.T("build_root") .. "  ›  " .. main.icon .. " " .. State.T("menu_" .. main.id)
		.. "  ›  " .. State.T("sub_" .. sub.id)
	clearChildren(menuWidgets.subTabs)
	for i, entry in ipairs(main.subs) do
		local active = (i == menuState.sub)
		local tab = button({
			Parent = menuWidgets.subTabs, Size = UDim2.new(0, 170, 1, 0), Color = active and COLORS.pink or COLORS.purple,
			LayoutOrder = i, MaxTextSize = 18,
		}, function()
			menuState.sub = i
			buildList.CanvasPosition = Vector2.new(0, 0)
			renderMenu()
		end)
		tab.Text = entry.icon .. " " .. State.T("sub_" .. entry.id)
	end
	clearChildren(buildList)
	for order, itemId in ipairs(sub.items) do
		itemCard(itemId, order)
	end
	task.defer(updateArrows)
end

updateArrows = function()
	if not buildList then
		return
	end
	local overflow = buildList.AbsoluteCanvasSize.X - buildList.AbsoluteWindowSize.X
	local x = buildList.CanvasPosition.X
	arrowLeft.Visible = overflow > 4 and x > 4
	arrowRight.Visible = overflow > 4 and x < overflow - 4
end

local function scrollList(direction)
	local overflow = math.max(0, buildList.AbsoluteCanvasSize.X - buildList.AbsoluteWindowSize.X)
	local step = buildList.AbsoluteWindowSize.X * 0.8
	local target = math.clamp(buildList.CanvasPosition.X + direction * step, 0, overflow)
	TweenService:Create(buildList, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CanvasPosition = Vector2.new(target, 0),
	}):Play()
end

local function buildBuildMenu()
	buildPanel = panel({
		Name = "BuildMenu",
		Size = UDim2.new(0, 900, 0, 350),
		Position = UDim2.new(0.5, 0, 1, -10),
		AnchorPoint = Vector2.new(0.5, 1),
		Visible = false,
		Parent = gui,
	})
	-- Baumenü offen: Figur bleibt stehen (Wischen im Menü läuft nicht mehr los)
	buildPanel:GetPropertyChangedSignal("Visible"):Connect(function()
		if Controllers and Controllers.BuildController then
			Controllers.BuildController.UpdateMenuFreeze(buildPanel.Visible)
		end
	end)
	-- Kopfzeile: Zurück · Pfad · Hilfe · Schließen (feste, getrennte Plätze)
	menuWidgets.back = button({
		Parent = buildPanel, Size = UDim2.new(0, 130, 0, 42), Position = UDim2.new(0, 10, 0, 10), Color = COLORS.blue, MaxTextSize = 20,
	}, function()
		menuState.level = 1
		renderMenu()
	end)
	bindText(menuWidgets.back, function()
		return State.T("back")
	end)
	menuWidgets.crumb = label({
		Size = UDim2.new(1, -270, 0, 42), Position = UDim2.new(0, 150, 0, 10),
		TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 22, Parent = buildPanel,
	})
	button({
		Parent = buildPanel, Text = "?", Size = UDim2.new(0, 42, 0, 42),
		Position = UDim2.new(1, -62, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.purple, Radius = 21,
	}, function()
		UI.OpenHelp()
	end)
	button({
		Parent = buildPanel, Text = "✖", Size = UDim2.new(0, 42, 0, 42),
		Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red,
	}, function()
		UI.CloseBuildMenu()
	end)

	-- Ebene 1: große Kacheln
	menuWidgets.level1 = create("Frame", {
		Size = UDim2.new(1, -20, 1, -76), Position = UDim2.new(0, 10, 0, 64), BackgroundTransparency = 1, Parent = buildPanel,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	-- Ebene 2: Unterkategorien + Bauteile
	menuWidgets.level2 = create("Frame", {
		Size = UDim2.new(1, 0, 1, -62), Position = UDim2.new(0, 0, 0, 62), BackgroundTransparency = 1, Visible = false, Parent = buildPanel,
	})
	menuWidgets.subTabs = create("Frame", {
		Size = UDim2.new(1, -20, 0, 38), Position = UDim2.new(0, 10, 0, 0), BackgroundTransparency = 1, Parent = menuWidgets.level2,
	}, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	buildList = create("ScrollingFrame", {
		Size = UDim2.new(1, -124, 1, -54),
		Position = UDim2.new(0, 62, 0, 46),
		BackgroundTransparency = 1,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		ElasticBehavior = Enum.ElasticBehavior.Always,
		Parent = menuWidgets.level2,
	}, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }),
	})
	arrowLeft = button({
		Parent = menuWidgets.level2, Text = "◀", Size = UDim2.new(0, 46, 1, -58),
		Position = UDim2.new(0, 10, 0, 48), Color = COLORS.pink, MaxTextSize = 30,
	}, function()
		scrollList(-1)
	end)
	arrowRight = button({
		Parent = menuWidgets.level2, Text = "▶", Size = UDim2.new(0, 46, 1, -58),
		Position = UDim2.new(1, -10, 0, 48), AnchorPoint = Vector2.new(1, 0), Color = COLORS.pink, MaxTextSize = 30,
	}, function()
		scrollList(1)
	end)
	buildList:GetPropertyChangedSignal("CanvasPosition"):Connect(updateArrows)
	buildList:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(updateArrows)
	buildList:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updateArrows)
end

function UI.ToggleBuildMenu()
	if buildPanel.Visible then
		UI.CloseBuildMenu()
	else
		UI.CloseAll()
		Controllers.BuildController.Exit()
		buildPanel.Visible = true
		renderMenu() -- merkt sich die letzte Kategorie, "Zurück" führt zur Übersicht
	end
end

function UI.CloseBuildMenu()
	buildPanel.Visible = false
end

---------------------------------------------------------------------------
-- Bau-Leiste (während man platziert)
---------------------------------------------------------------------------
local function buildBuildHud()
	local bar = create("Frame", {
		Name = "BuildHud",
		Size = UDim2.new(0, 620, 0, 118),
		Position = UDim2.new(0.5, 0, 1, -10),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	buildHud.frame = bar
	buildHud.title = label({
		Size = UDim2.new(1, 0, 0, 30),
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextStrokeTransparency = 0.3,
		Parent = bar,
	})
	buildHud.hint = label({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.new(0, 0, 0, 30),
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextStrokeTransparency = 0.3,
		MaxTextSize = 18,
		Parent = bar,
	})
	local row = create("Frame", {
		Size = UDim2.new(1, 0, 0, 58),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Parent = bar,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	buildHud.rotate = button({ Parent = row, Size = UDim2.new(0, 140, 1, 0), Color = COLORS.blue, LayoutOrder = 1 }, function()
		Controllers.BuildController.Rotate()
	end)
	bindText(buildHud.rotate, function()
		return "⟳ " .. State.T("rotate")
	end)
	buildHud.place = button({ Parent = row, Size = UDim2.new(0, 160, 1, 0), Color = COLORS.green, LayoutOrder = 2 }, function()
		Controllers.BuildController.PlaceCurrent()
	end)
	bindText(buildHud.place, function()
		return "✔ " .. State.T("place")
	end)
	local doneButton = button({ Parent = row, Size = UDim2.new(0, 140, 1, 0), Color = COLORS.red, LayoutOrder = 3 }, function()
		Controllers.BuildController.Exit()
		UI.ToggleBuildMenu()
	end)
	bindText(doneButton, function()
		return "✖ " .. State.T("done")
	end)
end

function UI.ShowBuildHud(itemId, demolish)
	buildHud.frame.Visible = true
	hud.column.Visible = false
	-- Drehen/Platzieren/Fertig sitzen unten in der Bau-Leiste (immer an derselben Stelle)
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	buildHud.rotate.Visible = not demolish
	buildHud.place.Visible = touch and not demolish
	if demolish then
		buildHud.title.Text = "🗑 " .. State.T("demolish")
		buildHud.hint.Text = State.T("demolish_hint", math.floor(Config.SELL_REFUND * 100))
	else
		local def = Catalog.Get(itemId)
		buildHud.title.Text = def.icon .. " " .. Catalog.Name(itemId, State.Lang()) .. "  ·  🪙 " .. State.Num(itemCost(itemId, def))
		buildHud.hint.Text = touch and State.T("build_hint_touch") or State.T("build_hint_pc")
	end
end

function UI.HideBuildHud()
	buildHud.frame.Visible = false
	hud.column.Visible = true
end

---------------------------------------------------------------------------
-- Verwalten (eigenes Bauteil angeklickt)
---------------------------------------------------------------------------
local manageWidgets = {}

local function buildManagePanel()
	managePanel = panel({
		Name = "Manage",
		Size = UDim2.new(0, 340, 0, 400),
		Position = UDim2.new(1, -170, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Visible = false,
		Parent = gui,
	})
	manageWidgets.title = label({ Size = UDim2.new(1, -60, 0, 40), Position = UDim2.new(0, 14, 0, 10), TextXAlignment = Enum.TextXAlignment.Left, Parent = managePanel })
	button({ Parent = managePanel, Text = "✖", Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red }, function()
		UI.CloseManage()
	end)
	manageWidgets.status = label({ Size = UDim2.new(1, -28, 0, 26), Position = UDim2.new(0, 14, 0, 54), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20, TextColor3 = COLORS.muted, Parent = managePanel })

	local ticketFrame = create("Frame", { Size = UDim2.new(1, -28, 0, 104), Position = UDim2.new(0, 14, 0, 86), BackgroundTransparency = 1, Parent = managePanel })
	manageWidgets.ticketFrame = ticketFrame
	local ticketLabel = label({ Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, Parent = ticketFrame })
	manageWidgets.ticketLabel = ticketLabel
	manageWidgets.priceHint = label({
		Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 0, 0, 80), MaxTextSize = 15,
		TextColor3 = COLORS.muted, Parent = ticketFrame,
	})
	manageWidgets.ticketValue = label({ Size = UDim2.new(0, 120, 0, 44), Position = UDim2.new(0.5, 0, 0, 30), AnchorPoint = Vector2.new(0.5, 0), Parent = ticketFrame })
	local function changeTicket(delta)
		if not manageModel then
			return
		end
		local uid = manageModel:GetAttribute("Uid")
		local def = Catalog.Get(manageModel:GetAttribute("ItemId"))
		local current = manageModel:GetAttribute("Ticket")
		if current == nil or current < 0 then
			current = Catalog.BasePrice(def)
		end
		local step = (Catalog.BasePrice(def) >= 20) and 5 or 1
		local newPrice = math.clamp(current + delta * step, 0, Catalog.MaxPrice(def, Config.TICKET_MAX_FACTOR))
		task.spawn(function()
			Remotes.Get("SetTicket"):InvokeServer(uid, newPrice)
			task.wait(0.2)
			UI.RefreshManage()
		end)
	end
	button({ Parent = ticketFrame, Text = "−", Size = UDim2.new(0, 60, 0, 44), Position = UDim2.new(0, 0, 0, 30), Color = COLORS.orange, MaxTextSize = 30 }, function()
		changeTicket(-1)
	end)
	button({ Parent = ticketFrame, Text = "+", Size = UDim2.new(0, 60, 0, 44), Position = UDim2.new(1, 0, 0, 30), AnchorPoint = Vector2.new(1, 0), Color = COLORS.green, MaxTextSize = 30 }, function()
		changeTicket(1)
	end)

	-- Hausmeister-Häuschen: weitere Hausmeister einstellen
	local staffFrame = create("Frame", { Size = UDim2.new(1, -28, 0, 150), Position = UDim2.new(0, 14, 0, 86), BackgroundTransparency = 1, Visible = false, Parent = managePanel })
	manageWidgets.staffFrame = staffFrame
	manageWidgets.staffLabel = label({ Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20, Parent = staffFrame })
	manageWidgets.staffHint = label({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, MaxTextSize = 15, TextColor3 = COLORS.muted, Parent = staffFrame })
	manageWidgets.staffHire = button({ Parent = staffFrame, Size = UDim2.new(1, 0, 0, 54), Position = UDim2.new(0, 0, 0, 80), Color = COLORS.green }, function()
		if manageModel then
			local uid = manageModel:GetAttribute("Uid")
			task.spawn(function()
				Remotes.Get("HireJanitor"):InvokeServer(uid)
				task.wait(0.3)
				UI.RefreshManage()
			end)
		end
	end)

	manageWidgets.rename = button({ Parent = managePanel, Size = UDim2.new(1, -28, 0, 46), Position = UDim2.new(0, 14, 0, 196), Color = COLORS.pink }, function()
		if manageModel then
			local uid = manageModel:GetAttribute("Uid")
			local current = manageModel:GetAttribute("CustomName") or ""
			UI.OpenRename("item", uid, current)
		end
	end)
	bindText(manageWidgets.rename, function()
		return State.T("rename")
	end)
	manageWidgets.finish = button({ Parent = managePanel, Size = UDim2.new(1, -28, 0, 46), Position = UDim2.new(0, 14, 1, -112), Color = COLORS.orange }, function()
		if manageModel then
			local uid = manageModel:GetAttribute("Uid")
			task.spawn(function()
				local ok, reason = Remotes.Get("InstantFinish"):InvokeServer(uid)
				if not ok and reason == "need_special" then
					UI.OpenShop("special")
				end
			end)
		end
	end)
	manageWidgets.sell = button({ Parent = managePanel, Size = UDim2.new(1, -28, 0, 46), Position = UDim2.new(0, 14, 1, -58), Color = COLORS.red }, function()
		if manageModel then
			local uid = manageModel:GetAttribute("Uid")
			UI.CloseManage()
			task.spawn(function()
				local ok, key = Remotes.Get("Remove"):InvokeServer(uid)
				if not ok and key then
					UI.Toast(State.T(key), COLORS.red)
				end
			end)
		end
	end)
end

function UI.RefreshManage()
	if not manageModel or not managePanel.Visible then
		return
	end
	if not manageModel.Parent then
		-- Modell wurde ersetzt (z. B. Baustelle fertig): neues Modell mit gleicher Uid suchen
		local plot = State.MyPlot()
		local uid = manageModel:GetAttribute("Uid")
		manageModel = nil
		if plot then
			for _, m in ipairs(plot.Items:GetChildren()) do
				if m:GetAttribute("Uid") == uid then
					manageModel = m
				end
			end
		end
		if not manageModel then
			UI.CloseManage()
			return
		end
	end
	local itemId = manageModel:GetAttribute("ItemId")
	local def = Catalog.Get(itemId)
	manageWidgets.title.Text = def.icon .. " " .. Catalog.Name(itemId, State.Lang())
	local remaining = (manageModel:GetAttribute("FinishAt") or 0) - workspace:GetServerTimeNow()
	local building = remaining > 0
	if building then
		manageWidgets.status.Text = State.T("under_construction", Localization.Duration(remaining))
		local tier = Config.GetInstantFinishTier(remaining)
		manageWidgets.finish.Text = State.T("finish_with_special", tier.special)
	else
		manageWidgets.status.Text = "✅ " .. State.T("open")
	end
	manageWidgets.finish.Visible = building
	manageWidgets.rename.Visible = (def.category == "ride" or def.category == "stall") and not building
	local custom = manageModel:GetAttribute("CustomName")
	if custom and custom ~= "" then
		manageWidgets.title.Text = def.icon .. " " .. custom
	end
	local hasPrice = Catalog.HasPrice(def)
	manageWidgets.ticketFrame.Visible = hasPrice and not building
	if hasPrice then
		local base = Catalog.BasePrice(def)
		local ticket = manageModel:GetAttribute("Ticket")
		if ticket == nil or ticket < 0 then
			ticket = base
		end
		manageWidgets.ticketLabel.Text = (def.category == "ride" and "🎟️ " .. State.T("ticket_price") or def.icon .. " " .. State.T("sell_price"))
			.. "  ·  " .. State.T("price_default", base)
		manageWidgets.ticketValue.Text = (ticket == 0) and State.T("free_ride") or ("🪙 " .. ticket)
		local ratio = (base > 0) and (ticket / base) or (1 + ticket / 3)
		if ratio > Config.PRICE_TOO_HIGH then
			manageWidgets.priceHint.Text = State.T("price_hint_high")
			manageWidgets.priceHint.TextColor3 = COLORS.red
		elseif ratio < 0.8 then
			manageWidgets.priceHint.Text = State.T("price_hint_low")
			manageWidgets.priceHint.TextColor3 = COLORS.green
		else
			manageWidgets.priceHint.Text = State.T("price_hint_ok")
			manageWidgets.priceHint.TextColor3 = COLORS.muted
		end
	end
	local isHut = def.tags ~= nil and def.tags.janitor == true
	manageWidgets.staffFrame.Visible = isHut and not building
	if isHut then
		local staff = manageModel:GetAttribute("Staff") or 1
		local plotModel = State.MyPlot()
		local hired = plotModel and plotModel:GetAttribute("WbJanitors") or staff
		local needed = plotModel and plotModel:GetAttribute("WbJanitorsNeeded") or 0
		manageWidgets.staffLabel.Text = State.T("janitor_staff", staff, Config.JANITORS_PER_HUT)
		if hired < needed then
			manageWidgets.staffHint.Text = State.T("janitor_need_more", hired, needed)
			manageWidgets.staffHint.TextColor3 = COLORS.red
		else
			manageWidgets.staffHint.Text = State.T("janitor_enough", hired, needed)
			manageWidgets.staffHint.TextColor3 = COLORS.green
		end
		if staff >= Config.JANITORS_PER_HUT then
			manageWidgets.staffHire.Text = State.T("janitor_hut_full")
			manageWidgets.staffHire.BackgroundColor3 = COLORS.grey
		else
			local cost = Config.JANITOR_HIRE_COST[staff] or Config.JANITOR_HIRE_COST[#Config.JANITOR_HIRE_COST]
			manageWidgets.staffHire.Text = State.T("janitor_hire", State.Num(cost))
			manageWidgets.staffHire.BackgroundColor3 = COLORS.green
		end
	end
	local refund = math.floor(def.cost * Config.SELL_REFUND)
	if def.special then
		refund = 0
	end
	manageWidgets.sell.Text = "🗑 " .. State.T("sell_for", refund)
end

function UI.OpenManage(model)
	UI.CloseAll()
	manageModel = model
	managePanel.Visible = true
	UI.RefreshManage()
end

function UI.CloseManage()
	managePanel.Visible = false
	manageModel = nil
end

---------------------------------------------------------------------------
-- Besuchen
---------------------------------------------------------------------------
local visitList

local function visitRow(order, text, buttonText, color, onClick)
	local row = create("Frame", {
		Size = UDim2.new(1, -8, 0, 48),
		BackgroundColor3 = COLORS.bg,
		LayoutOrder = order,
		Parent = visitList,
	}, { corner(12) })
	label({ Text = text, Size = UDim2.new(1, -150, 1, -10), Position = UDim2.new(0, 10, 0, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20, Parent = row })
	if buttonText then
		button({ Parent = row, Text = buttonText, Size = UDim2.new(0, 130, 1, -10), Position = UDim2.new(1, -5, 0, 5), AnchorPoint = Vector2.new(1, 0), Color = color or COLORS.blue, MaxTextSize = 18 }, onClick)
	end
end

local function header(order, text)
	label({ Text = text, Size = UDim2.new(1, -8, 0, 30), LayoutOrder = order, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.purple, Parent = visitList })
end

local function fillVisit()
	for _, child in ipairs(visitList:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local order = 1
	header(order, "📍 " .. State.T("visit_here"))
	order = order + 1
	local plots = workspace:FindFirstChild("Plots")
	if plots then
		for _, plotModel in ipairs(plots:GetChildren()) do
			local ownerId = plotModel:GetAttribute("OwnerUserId") or 0
			if ownerId ~= 0 and ownerId ~= player.UserId then
				local name = plotModel:GetAttribute("ParkName") or ""
				if name == "" then
					name = plotModel:GetAttribute("OwnerName") or "?"
				end
				local text = "🎡 " .. name .. "  🏆 " .. tostring(plotModel:GetAttribute("Rating") or 0) .. "%"
				if plotModel:GetAttribute("IsCopy") then
					text = text .. " (" .. State.T("visit_copy") .. ")"
				end
				visitRow(order, text, State.T("go"), COLORS.green, function()
					UI.CloseVisit()
					Remotes.Get("Visit"):InvokeServer(ownerId)
				end)
				order = order + 1
			end
		end
	end
	visitRow(order, "🎲 " .. State.T("visit_random"), State.T("teleport"), COLORS.orange, function()
		UI.CloseVisit()
		Remotes.Get("VisitRandom"):InvokeServer()
	end)
	order = order + 1
	header(order, "★ " .. State.T("visit_favorites"))
	order = order + 1
	local favorites = Remotes.Get("GetFavorites"):InvokeServer() or {}
	if #favorites == 0 then
		label({ Text = State.T("no_favorites"), Size = UDim2.new(1, -8, 0, 30), LayoutOrder = order, TextColor3 = COLORS.muted, MaxTextSize = 18, Parent = visitList })
	end
	for _, fav in ipairs(favorites) do
		order = order + 1
		visitRow(order, "⭐ " .. fav.name, State.T("teleport"), COLORS.blue, function()
			UI.CloseVisit()
			Remotes.Get("Visit"):InvokeServer(fav.userId)
		end)
	end
end

local function buildVisitPanel()
	visitPanel = panel({ Name = "Visit", Size = UDim2.new(0, 480, 0, 420), Visible = false, Parent = gui })
	local title = label({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.new(0, 16, 0, 10), TextXAlignment = Enum.TextXAlignment.Left, Parent = visitPanel })
	bindText(title, function()
		return "🧭 " .. State.T("visit_title")
	end)
	button({ Parent = visitPanel, Text = "✖", Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red }, function()
		UI.CloseVisit()
	end)
	visitList = create("ScrollingFrame", {
		Size = UDim2.new(1, -24, 1, -66),
		Position = UDim2.new(0, 12, 0, 56),
		BackgroundTransparency = 1,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = visitPanel,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

function UI.OpenVisit()
	UI.CloseAll()
	visitPanel.Visible = true
	task.spawn(fillVisit)
end

function UI.CloseVisit()
	visitPanel.Visible = false
end

---------------------------------------------------------------------------
-- Park-Banner (auf wessen Grundstück stehe ich?)
---------------------------------------------------------------------------
local function buildBanner()
	local frame = create("Frame", {
		Name = "ParkBanner",
		Size = UDim2.new(0, 520, 0, 44),
		Position = UDim2.new(0.5, 0, 0, 74),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = COLORS.purple,
		Visible = false,
		Parent = gui,
	}, { corner(22) })
	banner.frame = frame
	banner.label = label({ Size = UDim2.new(1, -195, 1, -10), Position = UDim2.new(0, 14, 0, 5), TextColor3 = Color3.fromRGB(255, 255, 255), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
	banner.fav = button({ Parent = frame, Size = UDim2.new(0, 170, 1, -8), Position = UDim2.new(1, -4, 0, 4), AnchorPoint = Vector2.new(1, 0), Color = COLORS.yellow, TextColor = COLORS.text, MaxTextSize = 18 }, function()
		if banner.ownerId == player.UserId then
			UI.RenamePark()
		elseif banner.ownerId then
			Remotes.Get("ToggleFavorite"):InvokeServer(banner.ownerId)
		end
	end)
end

local function updateBanner()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local plots = workspace:FindFirstChild("Plots")
	local found = nil
	if root and plots then
		local half = Config.GRID * Config.CELL / 2
		for _, plotModel in ipairs(plots:GetChildren()) do
			local gridCF = plotModel:GetAttribute("GridCFrame")
			if gridCF and (plotModel:GetAttribute("OwnerUserId") or 0) ~= 0 then
				-- Lage im Raster des Grundstücks (Feld 0,0 bei gridCF * (-half, 0, -half))
				local p = gridCF:PointToObjectSpace(root.Position) + Vector3.new(half, 0, half)
				local w = (plotModel:GetAttribute("GridW") or 40) * Config.CELL
				local d = (plotModel:GetAttribute("GridD") or 40) * Config.CELL
				if p.X >= 0 and p.X <= w and p.Z >= 0 and p.Z <= d then
					found = plotModel
					break
				end
			end
		end
	end
	if not found then
		banner.frame.Visible = false
		banner.ownerId = nil
		return
	end
	local ownerId = found:GetAttribute("OwnerUserId")
	banner.ownerId = ownerId
	banner.frame.Visible = true
	local parkName = found:GetAttribute("ParkName")
	banner.label.Size = UDim2.new(1, -195, 1, -10)
	if ownerId == player.UserId then
		local named = found:GetAttribute("CustomName") == true
		banner.label.Text = "🎪 " .. ((parkName and parkName ~= "") and parkName or State.T("your_park"))
		-- Ist der Park benannt, verschwindet der Knopf oben: Umbenennen nur noch am Eingangstor.
		banner.fav.Visible = not named
		banner.fav.Text = State.T("rename")
		if named then
			banner.label.Size = UDim2.new(1, -28, 1, -10)
		end
	else
		banner.label.Text = "🎪 " .. ((parkName and parkName ~= "") and parkName or State.T("park_of", found:GetAttribute("OwnerName") or "?"))
		banner.fav.Visible = true
		banner.fav.Text = State.IsFavorite(ownerId) and State.T("favorite_remove") or State.T("favorite_add")
	end
end

---------------------------------------------------------------------------
-- Offline-Bericht
---------------------------------------------------------------------------
function UI.ShowOfflineReport(report)
	if offlinePanel then
		offlinePanel:Destroy()
	end
	offlinePanel = panel({ Name = "Offline", Size = UDim2.new(0, 460, 0, 300), Parent = gui, StrokeColor = COLORS.yellow })
	label({ Text = "🌙 " .. State.T("offline_title"), Size = UDim2.new(1, -20, 0, 44), Position = UDim2.new(0, 10, 0, 12), MaxTextSize = 32, Parent = offlinePanel })
	local hours = math.floor(report.seconds / 3600)
	local minutes = math.floor((report.seconds % 3600) / 60)
	local awayText = (hours > 0) and (hours .. " h " .. minutes .. " min") or (minutes .. " min")
	label({
		Text = State.T("offline_body", awayText, State.Num(report.coins), report.rep),
		Size = UDim2.new(1, -30, 0, 80), Position = UDim2.new(0, 15, 0, 60), MaxTextSize = 22, TextWrapped = true, Parent = offlinePanel,
	})
	label({ Text = "🪙 +" .. State.Num(report.coins), Size = UDim2.new(1, -20, 0, 40), Position = UDim2.new(0, 10, 0, 142), TextColor3 = COLORS.orange, MaxTextSize = 34, Parent = offlinePanel })
	label({
		Text = State.T("offline_cap", report.capHours), Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 184),
		TextColor3 = COLORS.muted, MaxTextSize = 16, Parent = offlinePanel,
	})
	local collect = button({ Parent = offlinePanel, Size = UDim2.new(0, 190, 0, 50), Position = UDim2.new(0.5, 6, 1, -14), AnchorPoint = Vector2.new(0, 1), Color = COLORS.green }, function()
		offlinePanel:Destroy()
		offlinePanel = nil
	end)
	collect.Text = "✔ " .. State.T("collect")
	if not report.hasVault then
		local vault = button({ Parent = offlinePanel, Size = UDim2.new(0, 210, 0, 50), Position = UDim2.new(0.5, -6, 1, -14), AnchorPoint = Vector2.new(1, 1), Color = COLORS.orange, MaxTextSize = 18 }, function()
			task.spawn(function()
				Remotes.Get("BuyVault"):InvokeServer()
			end)
		end)
		vault.Text = "🔐 " .. State.T("offline_vault")
	else
		collect.Position = UDim2.new(0.5, 0, 1, -14)
		collect.AnchorPoint = Vector2.new(0.5, 1)
	end
end

---------------------------------------------------------------------------
-- Fahrt-Anzeige
---------------------------------------------------------------------------
local function buildRideHud()
	rideHud = create("Frame", {
		Name = "RideHud",
		Size = UDim2.new(0, 190, 0, 3 * 74),
		Position = UDim2.new(1, -10, 0.45, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- Großer Aussteigen-Knopf (Handy) – am PC geht auch E
	local leave = button({ Parent = rideHud, Size = UDim2.new(1, 0, 0, 64), Color = COLORS.red, LayoutOrder = 1, MaxTextSize = 26 }, function()
		Controllers.RideController.Leave()
	end)
	bindText(leave, function()
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		return "🚪 " .. State.T("ride_leave") .. (touch and "" or "  [E]")
	end)
	rideGoButton = button({ Parent = rideHud, Size = UDim2.new(1, 0, 0, 64), Color = COLORS.green, LayoutOrder = 2, MaxTextSize = 28 }, function()
		Controllers.RideController.SlideGo()
		rideGoButton.Visible = false
	end)
	bindText(rideGoButton, function()
		return "🚀 " .. State.T("slide_go")
	end)
	local cam = button({ Parent = rideHud, Size = UDim2.new(1, 0, 0, 54), Color = COLORS.purple, LayoutOrder = 3 }, function()
		Controllers.RideController.ToggleCamera()
	end)
	bindText(cam, function()
		return "📷 " .. State.T("ride_camera")
	end)
end

function UI.SetRiding(riding, party)
	rideHud.Visible = riding
	rideGoButton.Visible = riding and party == true
	hud.column.Visible = not riding and not buildHud.frame.Visible
end

---------------------------------------------------------------------------
-- Hotbar: gekaufte Sachen in rechter und linker Hand
---------------------------------------------------------------------------
local hotbar = {}
local inventoryData = {}

local function renderHotbar()
	if not hotbar.frame then
		return
	end
	for slot = 1, 2 do
		local widgets = hotbar.slots[slot]
		local item = inventoryData[slot]
		if item then
			local def = Catalog.Get(item.id)
			widgets.icon.Text = def and def.icon or "❓"
			widgets.icon.TextTransparency = 0
			widgets.name.Text = def and Catalog.Name(item.id, State.Lang()) or ""
			local dots = ""
			for i = 1, item.maxBites or 3 do
				dots = dots .. ((i <= item.bites) and "●" or "○")
			end
			widgets.bites.Text = dots
			widgets.frame.BackgroundColor3 = COLORS.bg
			widgets.stroke.Color = COLORS.pink
		else
			widgets.icon.Text = "✋"
			widgets.icon.TextTransparency = 0.6
			widgets.name.Text = State.T("hand_empty")
			widgets.bites.Text = ""
			widgets.frame.BackgroundColor3 = Color3.fromRGB(245, 240, 250)
			widgets.stroke.Color = COLORS.grey
		end
		widgets.hand.Text = (slot == 1 and State.T("hand_right") or State.T("hand_left")) .. "  [" .. slot .. "]"
	end
	local any = inventoryData[1] ~= nil or inventoryData[2] ~= nil
	hotbar.frame.BackgroundTransparency = any and 0.15 or 0.5
end

local function eatSlot(slot)
	if inventoryData[slot] then
		task.spawn(function()
			Remotes.Get("Eat"):InvokeServer(slot)
		end)
	end
end

---------------------------------------------------------------------------
-- Bowling: Spielstand, Ziel-Leiste und "Werfen!" (gut am Handy bedienbar)
---------------------------------------------------------------------------
local bowling = {}

local function buildBowling()
	local frame = panel({
		Name = "Bowling", Size = UDim2.new(0, 460, 0, 250), Position = UDim2.new(0.5, 0, 1, -140),
		AnchorPoint = Vector2.new(0.5, 1), Visible = false, Parent = gui, StrokeColor = COLORS.pink,
	})
	bowling.frame = frame
	bowling.title = label({ Size = UDim2.new(1, -150, 0, 34), Position = UDim2.new(0, 14, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 24, Parent = frame })
	button({ Parent = frame, Size = UDim2.new(0, 120, 0, 40), Position = UDim2.new(1, -10, 0, 8), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red, MaxTextSize = 18 }, function()
		task.spawn(function()
			Remotes.Get("BowlingLeave"):InvokeServer()
		end)
	end).Name = "Leave"
	bindText(frame:FindFirstChild("Leave"), function()
		return "✖ " .. State.T("bowl_leave")
	end)
	bowling.scores = label({ Size = UDim2.new(1, -28, 0, 60), Position = UDim2.new(0, 14, 0, 46), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 18, Parent = frame })
	bowling.info = label({ Size = UDim2.new(1, -28, 0, 24), Position = UDim2.new(0, 14, 0, 108), TextColor3 = COLORS.muted, MaxTextSize = 17, Parent = frame })
	-- Ziel-Leiste: Pfeil pendelt hin und her, Mitte = grün
	local bar = create("Frame", { Size = UDim2.new(1, -28, 0, 26), Position = UDim2.new(0, 14, 0, 138), BackgroundColor3 = COLORS.red, Parent = frame }, { corner(13) })
	create("Frame", { Size = UDim2.new(0.44, 0, 1, 0), Position = UDim2.new(0.28, 0, 0, 0), BackgroundColor3 = COLORS.yellow, Parent = bar }, { corner(13) })
	create("Frame", { Size = UDim2.new(0.14, 0, 1, 0), Position = UDim2.new(0.43, 0, 0, 0), BackgroundColor3 = COLORS.green, Parent = bar }, { corner(13) })
	bowling.marker = label({ Text = "▼", Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(0.5, 0, 0, -22), AnchorPoint = Vector2.new(0.5, 0), MaxTextSize = 26, Parent = bar })
	bowling.bar = bar
	bowling.throw = button({ Parent = frame, Size = UDim2.new(0, 220, 0, 64), Position = UDim2.new(0.5, 0, 1, -10), AnchorPoint = Vector2.new(0.5, 1), Color = COLORS.green, MaxTextSize = 30 }, function()
		if not bowling.yourTurn then
			return
		end
		bowling.yourTurn = false
		bowling.throw.Visible = false
		local aim = bowling.aim or 0.5
		task.spawn(function()
			Remotes.Get("BowlingThrow"):InvokeServer(aim)
		end)
	end)
	bindText(bowling.throw, function()
		return "🎳 " .. State.T("bowl_throw")
	end)
	bowling.go = button({ Parent = frame, Size = UDim2.new(0, 220, 0, 64), Position = UDim2.new(0.5, 0, 1, -10), AnchorPoint = Vector2.new(0.5, 1), Color = COLORS.pink, MaxTextSize = 30 }, function()
		task.spawn(function()
			Remotes.Get("BowlingGo"):InvokeServer()
		end)
	end)
	bindText(bowling.go, function()
		return "🚀 " .. State.T("slide_go")
	end)
	-- Pfeil bewegen, solange man dran ist
	local t = 0
	game:GetService("RunService").RenderStepped:Connect(function(dt)
		if bowling.frame.Visible and bowling.yourTurn then
			t = t + dt
			local v = (math.sin(t * 2.6) + 1) / 2
			bowling.aim = v
			bowling.marker.Position = UDim2.new(v, 0, 0, -22)
		end
	end)
	Remotes.Get("Bowling").OnClientEvent:Connect(function(data)
		UI.ShowBowling(data)
	end)
end

function UI.ShowBowling(data)
	if not bowling.frame then
		return
	end
	if type(data) ~= "table" or not data.active then
		bowling.frame.Visible = false
		bowling.yourTurn = false
		hotbar.bowling = false
		return
	end
	bowling.frame.Visible = true
	hotbar.bowling = true
	if data.state == "joining" then
		bowling.title.Text = "🎳 🎉"
		bowling.info.Text = State.T("bowl_wait", #data.players, data.secondsLeft or 0)
	elseif data.state == "done" then
		bowling.title.Text = "🏆 " .. State.T("bowl_game_over")
		bowling.info.Text = State.T("bowl_winner", data.winner or "", "")
	else
		bowling.title.Text = "🎳 " .. State.T("bowl_frame", data.frame, data.frames, data.throwNo)
		if data.yourTurn then
			bowling.info.Text = State.T("bowl_your_turn") .. "  ⏱ " .. (data.secondsLeft or 0)
		else
			bowling.info.Text = State.T("bowl_turn_of", data.turnName or "")
		end
	end
	local lines = {}
	for _, p in ipairs(data.players or {}) do
		local mark = (p.name == data.turnName and data.state == "playing") and "▶ " or "   "
		table.insert(lines, mark .. p.name .. ":  " .. p.score)
	end
	bowling.scores.Text = table.concat(lines, "     ")
	local myTurn = data.yourTurn == true
	if myTurn and not bowling.yourTurn then
		bowling.throw.Visible = true
	end
	bowling.yourTurn = myTurn
	bowling.throw.Visible = myTurn
	bowling.bar.Visible = myTurn
	bowling.go.Visible = data.state == "joining"
end

---------------------------------------------------------------------------
-- Kartbahn: Rundenanzeige (oben), Ampel-Countdown, Rennen-Lobby, Ergebnis, Tuning-Werkstatt
---------------------------------------------------------------------------
local kartHud = {}
local tuningPanel

local function fmtLap(t)
	if not t then
		return "–:––"
	end
	local m = math.floor(t / 60)
	return string.format("%d:%05.2f", m, t - m * 60)
end

local function buildKartHud()
	local frame = panel({
		Name = "KartHud", Size = UDim2.new(0, 420, 0, 118), Position = UDim2.new(0.5, 0, 0, 120),
		AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = gui, StrokeColor = COLORS.red,
	})
	kartHud.frame = frame
	kartHud.title = label({ Size = UDim2.new(0.5, -14, 0, 30), Position = UDim2.new(0, 14, 0, 6), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 22, Parent = frame })
	kartHud.pos = label({ Size = UDim2.new(0.5, -14, 0, 30), Position = UDim2.new(0.5, 0, 0, 6), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COLORS.red, MaxTextSize = 26, Parent = frame })
	kartHud.time = label({ Size = UDim2.new(1, -28, 0, 42), Position = UDim2.new(0, 14, 0, 36), MaxTextSize = 38, Parent = frame })
	kartHud.info = label({ Size = UDim2.new(1, -28, 0, 28), Position = UDim2.new(0, 14, 0, 82), TextColor3 = COLORS.muted, MaxTextSize = 18, Parent = frame })
	-- großer Countdown in der Bildschirmmitte
	kartHud.count = label({
		Size = UDim2.new(0, 300, 0, 160), Position = UDim2.new(0.5, 0, 0.38, 0), AnchorPoint = Vector2.new(0.5, 0.5),
		TextColor3 = COLORS.yellow, TextStrokeTransparency = 0.2, Visible = false, MaxTextSize = 140, Parent = gui,
	})
	-- Rennen sofort starten (ab 2 Fahrern)
	kartHud.go = button({ Parent = gui, Size = UDim2.new(0, 240, 0, 66), Position = UDim2.new(0.5, 0, 0, 246), AnchorPoint = Vector2.new(0.5, 0), Color = COLORS.green, MaxTextSize = 30 }, function()
		task.spawn(function()
			Remotes.Get("KartGo"):InvokeServer()
		end)
	end)
	kartHud.go.Visible = false
	bindText(kartHud.go, function()
		return "🚀 " .. State.T("slide_go")
	end)
	game:GetService("RunService").RenderStepped:Connect(function()
		UI.UpdateKartHud()
	end)
	Remotes.Get("Kart").OnClientEvent:Connect(function(data)
		UI.ShowKart(data)
	end)
end

function UI.UpdateKartHud()
	local d = kartHud.data
	if not d or not kartHud.frame.Visible then
		kartHud.count.Visible = false
		return
	end
	local now = workspace:GetServerTimeNow()
	-- Countdown (Ampel)
	local goAt = d.goAt
	if goAt and now < goAt + 0.8 then
		kartHud.count.Visible = true
		local left = goAt - now
		kartHud.count.Text = (left > 0) and tostring(math.ceil(left)) or State.T("kart_go")
		kartHud.count.TextColor3 = (left > 0) and COLORS.red or COLORS.green
	else
		kartHud.count.Visible = false
	end
	if d.state == "lobby" then
		local left = math.max(0, math.ceil((d.lobbyUntil or now) - now))
		kartHud.time.Text = "⏳ " .. left .. " s"
		kartHud.info.Text = State.T("kart_lobby", d.total or 1)
		return
	end
	if d.finished then
		kartHud.time.Text = "🏁 " .. State.T("kart_finished_short")
	elseif d.lapStart and (not goAt or now >= goAt) then
		kartHud.time.Text = "⏱ " .. fmtLap(now - d.lapStart)
	else
		kartHud.time.Text = "⏱ " .. fmtLap(0)
	end
	local extra = ""
	if d.mode == "practice" and d.endsAt then
		extra = "   ⌛ " .. math.max(0, math.ceil(d.endsAt - now)) .. " s"
	end
	kartHud.info.Text = State.T("kart_best_last", fmtLap(d.best), fmtLap(d.lastLap)) .. extra
end

local function showKartResults(results)
	local p = panel({ Name = "KartResults", Size = UDim2.new(0, 460, 0, 120 + #results * 40), Parent = gui, StrokeColor = COLORS.yellow })
	label({ Text = "🏁 " .. State.T("kart_results"), Size = UDim2.new(1, -20, 0, 40), Position = UDim2.new(0, 10, 0, 10), MaxTextSize = 30, Parent = p })
	for i, r in ipairs(results) do
		local medal = (i == 1) and "🥇" or (i == 2) and "🥈" or (i == 3) and "🥉" or (i .. ".")
		local line = medal .. "  " .. r.name .. "   " .. (r.time and fmtLap(r.time) or "DNF")
		if (r.reward or 0) > 0 then
			line = line .. "   +" .. r.reward .. " 🪙"
		end
		label({ Text = line, Size = UDim2.new(1, -30, 0, 34), Position = UDim2.new(0, 15, 0, 54 + (i - 1) * 40), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 22, Parent = p })
	end
	button({ Parent = p, Text = "OK", Size = UDim2.new(0, 140, 0, 46), Position = UDim2.new(0.5, 0, 1, -10), AnchorPoint = Vector2.new(0.5, 1), Color = COLORS.green }, function()
		p:Destroy()
	end)
	task.delay(12, function()
		if p.Parent then
			p:Destroy()
		end
	end)
end

function UI.ShowKart(data)
	if type(data) ~= "table" or not kartHud.frame then
		return
	end
	if data.shop then
		UI.OpenTuning()
		return
	end
	if data.record then
		UI.Toast("🏆 " .. State.T("kart_record", fmtLap(data.record)), COLORS.green)
		return
	end
	if data.results then
		showKartResults(data.results)
	end
	if not data.active then
		kartHud.data = nil
		kartHud.frame.Visible = false
		kartHud.count.Visible = false
		kartHud.go.Visible = false
		return
	end
	kartHud.data = data
	kartHud.frame.Visible = true
	if data.mode == "race" then
		kartHud.title.Text = "🏁 " .. State.T("kart_lap", math.max(1, data.lap or 1), data.laps or 3)
		kartHud.pos.Text = State.T("kart_pos", data.position or 1, data.total or 1)
	else
		kartHud.title.Text = "🏎️ " .. State.T("kart_practice") .. ((data.lap or 0) > 0 and ("  · " .. State.T("kart_lap_n", data.lap)) or "")
		kartHud.pos.Text = ""
	end
	kartHud.go.Visible = data.canGo == true
	UI.UpdateKartHud()
end

-- Tuning-Werkstatt: Motor, Reifen, Lackierung
local tuningTab = "engine"
function UI.OpenTuning(tab)
	UI.CloseAll()
	if tuningPanel then
		tuningPanel:Destroy()
	end
	tuningTab = tab or tuningTab
	local K = Config.Kart
	local kart = State.data.kart or { engine = "E1", tire = "T1", skin = "Red", owned = {} }
	local owned = kart.owned or {}
	tuningPanel = panel({ Name = "Tuning", Size = UDim2.new(0, 720, 0, 430), Parent = gui, StrokeColor = COLORS.red })
	label({ Text = "🔧 " .. State.T("kart_tuning_title"), Size = UDim2.new(0, 220, 0, 40), Position = UDim2.new(0, 16, 0, 12), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 28, Parent = tuningPanel })
	button({ Parent = tuningPanel, Text = "✖", Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red }, function()
		tuningPanel:Destroy()
		tuningPanel = nil
	end)
	local tabs = {
		{ id = "engine", key = "kart_tab_engine", color = COLORS.red },
		{ id = "tire", key = "kart_tab_tire", color = COLORS.blue },
		{ id = "skin", key = "kart_tab_skin", color = COLORS.pink },
	}
	for i, t in ipairs(tabs) do
		button({
			Parent = tuningPanel, Text = State.T(t.key), Size = UDim2.new(0, 140, 0, 40),
			Position = UDim2.new(0, 240 + (i - 1) * 150, 0, 12),
			Color = (t.id == tuningTab) and t.color or COLORS.grey, MaxTextSize = 18,
		}, function()
			UI.OpenTuning(t.id)
		end)
	end
	-- aktuelle Werte
	local engine = Config.KartPart(K.Engines, kart.engine)
	local tire = Config.KartPart(K.Tires, kart.tire)
	label({
		Text = State.T("kart_current", engine.ps, engine.ccm, math.floor(engine.top * 1.6), math.floor(tire.grip * 100)),
		Size = UDim2.new(1, -32, 0, 30), Position = UDim2.new(0, 16, 0, 60), TextColor3 = COLORS.muted, MaxTextSize = 18, Parent = tuningPanel,
	})
	local row = create("ScrollingFrame", {
		Size = UDim2.new(1, -32, 0, 250), Position = UDim2.new(0, 16, 0, 96), BackgroundTransparency = 1,
		ScrollBarThickness = 6, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(), Parent = tuningPanel,
	}, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 4) }),
	})
	label({
		Text = State.T("kart_tuning_note"), Size = UDim2.new(1, -32, 0, 30), Position = UDim2.new(0, 16, 1, -44),
		TextColor3 = COLORS.muted, TextWrapped = true, MaxTextSize = 16, Parent = tuningPanel,
	})
	local function act(action, id)
		task.spawn(function()
			local ok = Remotes.Get("KartShop"):InvokeServer(action, id)
			if ok and action ~= "robux" then
				-- neuen Stand abwarten, dann neu zeichnen
				task.wait(0.4)
				if tuningPanel then
					UI.OpenTuning(tuningTab)
				end
			end
		end)
	end
	local list, field
	if tuningTab == "engine" then
		list, field = K.Engines, "engine"
	elseif tuningTab == "tire" then
		list, field = K.Tires, "tire"
	else
		list, field = K.Skins, "skin"
	end
	for i, item in ipairs(list) do
		local isOwned = owned[item.id] == true or (item.cost or 0) == 0
		local equipped = kart[field] == item.id
		local color = equipped and COLORS.green or COLORS.purple
		local card = create("Frame", {
			Size = UDim2.new(0, 158, 0, 230), BackgroundColor3 = COLORS.bg, LayoutOrder = i, Parent = row,
		}, { corner(16), stroke(color, equipped and 4 or 2) })
		local icon, title, desc
		if field == "engine" then
			icon = string.rep("🔥", i)
			title = item.ccm .. " ccm"
			desc = State.T("kart_engine_desc", item.ps, math.floor(item.top * 1.6))
		elseif field == "tire" then
			icon = item.icon or "⚫"
			title = State.T("kart_tire_" .. item.id)
			desc = State.T("kart_grip", math.floor(item.grip * 100))
		else
			icon = ""
			title = State.T("kart_skin_" .. item.id)
			desc = ""
			local swatch = create("Frame", { Size = UDim2.new(0, 70, 0, 36), Position = UDim2.new(0.5, 0, 0, 10), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = item.color, Parent = card }, { corner(10), stroke(item.rim, 3) })
			swatch.Name = "Swatch"
		end
		label({ Text = icon, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0, 8), MaxTextSize = 30, Parent = card })
		label({ Text = title, Size = UDim2.new(1, -10, 0, 26), Position = UDim2.new(0, 5, 0, 52), MaxTextSize = 20, Parent = card })
		label({ Text = desc, Size = UDim2.new(1, -10, 0, 44), Position = UDim2.new(0, 5, 0, 80), TextWrapped = true, TextColor3 = COLORS.muted, MaxTextSize = 15, Parent = card })
		if equipped then
			label({ Text = "✅ " .. State.T("kart_equipped"), Size = UDim2.new(1, -20, 0, 44), Position = UDim2.new(0, 10, 1, -10), AnchorPoint = Vector2.new(0, 1), TextColor3 = COLORS.green, MaxTextSize = 18, Parent = card })
		elseif isOwned then
			button({ Parent = card, Text = State.T("kart_equip"), Size = UDim2.new(1, -20, 0, 44), Position = UDim2.new(0, 10, 1, -10), AnchorPoint = Vector2.new(0, 1), Color = COLORS.blue, MaxTextSize = 18 }, function()
				act("equip", item.id)
			end)
		else
			local afford = (State.data.coins or 0) >= item.cost
			button({ Parent = card, Text = "🪙 " .. State.Num(item.cost), Size = UDim2.new(1, -20, 0, 44), Position = UDim2.new(0, 10, 1, -10), AnchorPoint = Vector2.new(0, 1), Color = afford and COLORS.green or COLORS.grey, MaxTextSize = 18 }, function()
				act("buy", item.id)
			end)
			if item.product then
				button({ Parent = card, Text = "⚡ " .. item.robux .. " R$", Size = UDim2.new(1, -20, 0, 36), Position = UDim2.new(0, 10, 1, -60), AnchorPoint = Vector2.new(0, 1), Color = COLORS.orange, MaxTextSize = 16 }, function()
					act("robux", item.id)
				end)
			end
		end
	end
end

local function buildHotbar()
	hotbar.frame = create("Frame", {
		Name = "Hotbar",
		Size = UDim2.new(0, 250, 0, 120),
		Position = UDim2.new(0.5, 0, 1, -10),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = COLORS.purple,
		BackgroundTransparency = 0.5,
		Parent = gui,
	}, {
		corner(22),
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	hotbar.slots = {}
	for slot = 1, 2 do
		local frame = create("TextButton", {
			Size = UDim2.new(0, 110, 0, 104),
			BackgroundColor3 = COLORS.bg,
			AutoButtonColor = true,
			Text = "",
			LayoutOrder = 3 - slot, -- linke Hand links, rechte Hand rechts
			Parent = hotbar.frame,
		}, { corner(18) })
		local strokeObj = stroke(COLORS.pink, 3)
		strokeObj.Parent = frame
		local widgets = {
			frame = frame,
			stroke = strokeObj,
			hand = label({ Size = UDim2.new(1, -8, 0, 16), Position = UDim2.new(0, 4, 0, 4), TextColor3 = COLORS.muted, MaxTextSize = 13, Parent = frame }),
			icon = label({ Size = UDim2.new(1, 0, 0, 44), Position = UDim2.new(0, 0, 0, 20), MaxTextSize = 40, Parent = frame }),
			name = label({ Size = UDim2.new(1, -8, 0, 18), Position = UDim2.new(0, 4, 0, 64), MaxTextSize = 14, Parent = frame }),
			bites = label({ Size = UDim2.new(1, -8, 0, 16), Position = UDim2.new(0, 4, 0, 84), TextColor3 = COLORS.pink, MaxTextSize = 15, Parent = frame }),
		}
		frame.Activated:Connect(function()
			eatSlot(slot)
		end)
		hotbar.slots[slot] = widgets
	end
	renderHotbar()
	Remotes.Get("Inventory").OnClientEvent:Connect(function(list)
		inventoryData = list or {}
		renderHotbar()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.One then
			eatSlot(1)
		elseif input.KeyCode == Enum.KeyCode.Two then
			eatSlot(2)
		end
	end)
	-- Standard-Rucksack von Roblox ausblenden (wir haben eine eigene Hotbar)
	task.spawn(function()
		for _ = 1, 10 do
			local ok = pcall(function()
				game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end)
			if ok then
				break
			end
			task.wait(1)
		end
	end)
	-- Während Baumenü/Bau-Modus ausblenden
	task.spawn(function()
		while true do
			hotbar.frame.Visible = not buildPanel.Visible and not buildHud.frame.Visible and not hotbar.bowling
			task.wait(0.2)
		end
	end)
end

---------------------------------------------------------------------------
-- Special-Coins-Shop und Erklärungen
---------------------------------------------------------------------------
local shopPanel, helpPanel

local shopTab = "coins"

local function shopCard(parent, order, color, icon, title, desc, priceText, owned, onBuy)
	local card = create("Frame", {
		Size = UDim2.new(0, 150, 0, 196), BackgroundColor3 = COLORS.bg, LayoutOrder = order, Parent = parent,
	}, { corner(16), stroke(color, 3) })
	label({ Text = icon, Size = UDim2.new(1, 0, 0, 42), Position = UDim2.new(0, 0, 0, 6), MaxTextSize = 34, Parent = card })
	label({ Text = title, Size = UDim2.new(1, -10, 0, 26), Position = UDim2.new(0, 5, 0, 50), MaxTextSize = 19, Parent = card })
	label({
		Text = desc or "", Size = UDim2.new(1, -10, 0, 40), Position = UDim2.new(0, 5, 0, 78), TextWrapped = true,
		TextColor3 = COLORS.muted, MaxTextSize = 14, Parent = card,
	})
	if owned then
		label({ Text = State.T("shop_owned"), Size = UDim2.new(1, -20, 0, 44), Position = UDim2.new(0, 10, 1, -10), AnchorPoint = Vector2.new(0, 1), TextColor3 = COLORS.green, MaxTextSize = 20, Parent = card })
	else
		button({ Parent = card, Text = priceText, Size = UDim2.new(1, -20, 0, 46), Position = UDim2.new(0, 10, 1, -10), AnchorPoint = Vector2.new(0, 1), Color = COLORS.green }, function()
			task.spawn(onBuy)
		end)
	end
	return card
end

function UI.OpenShop(tab)
	UI.CloseAll()
	if shopPanel then
		shopPanel:Destroy()
	end
	shopTab = tab or shopTab
	shopPanel = panel({ Name = "Shop", Size = UDim2.new(0, 720, 0, 420), Parent = gui, StrokeColor = COLORS.orange })
	label({ Text = "🛒 " .. State.T("shop_main"), Size = UDim2.new(0, 150, 0, 40), Position = UDim2.new(0, 16, 0, 12), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 30, Parent = shopPanel })
	button({ Parent = shopPanel, Text = "✖", Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red }, function()
		shopPanel:Destroy()
		shopPanel = nil
	end)
	-- Reiter
	local tabs = {
		{ id = "coins", key = "shop_tab_coins", color = COLORS.yellow },
		{ id = "special", key = "shop_tab_special", color = COLORS.blue },
		{ id = "boosts", key = "shop_tab_boosts", color = COLORS.pink },
	}
	for i, t in ipairs(tabs) do
		local active = (t.id == shopTab)
		button({
			Parent = shopPanel, Text = State.T(t.key), Size = UDim2.new(0, 150, 0, 40),
			Position = UDim2.new(0, 170 + (i - 1) * 160, 0, 12),
			Color = active and t.color or COLORS.grey, MaxTextSize = 18,
		}, function()
			UI.OpenShop(t.id)
		end)
	end
	local info = label({
		Size = UDim2.new(1, -32, 0, 44), Position = UDim2.new(0, 16, 0, 62),
		TextWrapped = true, TextColor3 = COLORS.muted, MaxTextSize = 18, Parent = shopPanel,
	})
	local row = create("ScrollingFrame", {
		Size = UDim2.new(1, -32, 0, 210), Position = UDim2.new(0, 16, 0, 112), BackgroundTransparency = 1,
		ScrollBarThickness = 6, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(), Parent = shopPanel,
	}, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIPadding", { PaddingTop = UDim.new(0, 14), PaddingLeft = UDim.new(0, 4) }),
	})
	label({
		Text = State.T("shop_robux_note"), Size = UDim2.new(1, -32, 0, 30), Position = UDim2.new(0, 16, 1, -44),
		TextColor3 = COLORS.muted, MaxTextSize = 16, Parent = shopPanel,
	})

	if shopTab == "coins" then
		info.Text = State.T("shop_coins_info")
		for i, pack in ipairs(Config.CoinPacks) do
			local desc = State.T("cap_coins")
			if (pack.bonus or 0) > 0 then
				desc = desc .. "\n" .. State.T("pack_bonus", pack.bonus)
			end
			local card = shopCard(row, i, pack.best and COLORS.pink or COLORS.yellow, pack.icon or "💰", State.Num(pack.amount), desc, State.Num(pack.robux) .. " R$", false, function()
				Remotes.Get("BuyCoins"):InvokeServer(i)
			end)
			if pack.best or pack.popular then
				local tag = create("Frame", {
					Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, -10),
					BackgroundColor3 = pack.best and COLORS.pink or COLORS.orange, Parent = card,
				}, { corner(11) })
				label({ Text = State.T(pack.best and "pack_best" or "pack_popular"), Size = UDim2.new(1, -8, 1, -2), Position = UDim2.new(0, 4, 0, 1), TextColor3 = Color3.fromRGB(255, 255, 255), MaxTextSize = 14, Parent = tag })
			end
		end
	elseif shopTab == "special" then
		info.Text = State.T("help_special")
		for i, pack in ipairs(Config.SpecialCoinPacks) do
			shopCard(row, i, COLORS.blue, string.rep("💎", math.min(i, 3)), tostring(pack.amount), "Special Coins", pack.robux .. " R$", false, function()
				Remotes.Get("BuySpecialCoins"):InvokeServer(i)
			end)
		end
	else
		info.Text = State.T("shop_boosts_info")
		local b = Config.BOOST_PRODUCT
		shopCard(row, 1, COLORS.orange, "🚀", State.T("boost_name"), State.T("boost_desc", b.minutes), b.robux .. " R$", false, function()
			Remotes.Get("BuyBoost"):InvokeServer()
		end)
		for i, p in ipairs(Config.GamePassInfo) do
			local owned = (State.data.passes or {})[p.key] == true or (p.key == "OfflineVault" and State.data.hasVault)
			shopCard(row, i + 1, COLORS.pink, p.icon, State.T("pass_" .. p.key), State.T("passdesc_" .. p.key), p.robux .. " R$", owned, function()
				Remotes.Get("BuyPass"):InvokeServer(p.key)
			end)
		end
	end
end

---------------------------------------------------------------------------
-- Ton-Menü: drei Regler mit großen −/+ Knöpfen (gut am Handy bedienbar)
---------------------------------------------------------------------------
local soundPanel
local mascotPanel
function UI.OpenSound()
	UI.CloseAll()
	local sound = Controllers and Controllers.Sound
	if not sound then
		return
	end
	if soundPanel then
		soundPanel:Destroy()
	end
	soundPanel = panel({ Name = "SoundMenu", Size = UDim2.new(0, 520, 0, 340), Parent = gui, StrokeColor = COLORS.blue })
	label({ Text = "🔊 " .. State.T("sound_title"), Size = UDim2.new(1, -70, 0, 40), Position = UDim2.new(0, 16, 0, 12), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 28, Parent = soundPanel })
	button({ Parent = soundPanel, Text = "✖", Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red }, function()
		soundPanel:Destroy()
		soundPanel = nil
	end)
	local rows = { { "music", "sound_music", COLORS.purple }, { "rides", "sound_rides", COLORS.pink }, { "effects", "sound_effects", COLORS.orange } }
	for i, row in ipairs(rows) do
		local kind, key, color = row[1], row[2], row[3]
		local y = 64 + (i - 1) * 88
		label({ Text = State.T(key), Size = UDim2.new(1, -32, 0, 26), Position = UDim2.new(0, 16, 0, y), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20, Parent = soundPanel })
		local track = create("TextButton", {
			Size = UDim2.new(1, -220, 0, 22), Position = UDim2.new(0, 80, 0, y + 42), BackgroundColor3 = Color3.fromRGB(230, 225, 240),
			AutoButtonColor = false, Text = "", Parent = soundPanel,
		}, { corner(11) })
		local fill = create("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = color, Parent = track }, { corner(11) })
		local value = label({ Size = UDim2.new(0, 70, 0, 44), Position = UDim2.new(1, -16, 0, y + 31), AnchorPoint = Vector2.new(1, 0), MaxTextSize = 22, Parent = soundPanel })
		local function refresh()
			local v = sound.GetVolume(kind)
			fill.Size = UDim2.new(v / 100, 0, 1, 0)
			value.Text = (v == 0) and "🔇" or (v .. " %")
		end
		local function set(v)
			sound.SetVolume(kind, v)
			refresh()
		end
		button({ Parent = soundPanel, Text = "−", Size = UDim2.new(0, 52, 0, 44), Position = UDim2.new(0, 16, 0, y + 31), Color = color, MaxTextSize = 30 }, function()
			set(sound.GetVolume(kind) - 10)
		end)
		button({ Parent = soundPanel, Text = "+", Size = UDim2.new(0, 52, 0, 44), Position = UDim2.new(1, -92, 0, y + 31), AnchorPoint = Vector2.new(1, 0), Color = color, MaxTextSize = 30 }, function()
			set(sound.GetVolume(kind) + 10)
		end)
		-- Antippen/Ziehen auf dem Balken setzt den Wert direkt
		local dragging = false
		local function fromInput(input)
			local rel = (input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
			set(math.floor(math.clamp(rel, 0, 1) * 20 + 0.5) * 5)
		end
		track.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				fromInput(input)
			end
		end)
		track.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
		local moveConn
		moveConn = UserInputService.InputChanged:Connect(function(input)
			if not track.Parent then
				moveConn:Disconnect()
				return
			end
			if dragging and soundPanel and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				fromInput(input)
			end
		end)
		refresh()
	end
end

---------------------------------------------------------------------------
-- Park-Maskottchen: auswählen und freischalten
---------------------------------------------------------------------------

function UI.OpenMascots()
	UI.CloseAll()
	mascotPanel = panel({ Name = "Mascots", Size = UDim2.new(0, 660, 0, 400), Parent = gui, StrokeColor = COLORS.yellow })
	label({ Text = "🧸 " .. State.T("mascots_title"), Size = UDim2.new(1, -80, 0, 40), Position = UDim2.new(0, 16, 0, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 28, Parent = mascotPanel })
	label({ Text = State.T("mascots_hint"), Size = UDim2.new(1, -32, 0, 24), Position = UDim2.new(0, 16, 0, 50), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.muted, MaxTextSize = 16, Parent = mascotPanel })
	button({ Parent = mascotPanel, Text = "✖", Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red }, function()
		mascotPanel:Destroy()
		mascotPanel = nil
	end)
	local row = create("Frame", { Size = UDim2.new(1, -32, 1, -96), Position = UDim2.new(0, 16, 0, 82), BackgroundTransparency = 1, Parent = mascotPanel }, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local owned = State.data.mascots or {}
	local level = State.data.reputation or 0
	local function act(fn)
		task.spawn(function()
			fn()
			task.wait(0.4)
			if mascotPanel then
				UI.OpenMascots()
			end
		end)
	end
	for i, info in ipairs(Config.Mascots) do
		local def = Catalog.Get(info.id)
		local isOwned = owned[info.id] == true
		local color = isOwned and COLORS.green or COLORS.grey
		local card = create("Frame", { Size = UDim2.new(0, 196, 1, 0), BackgroundColor3 = COLORS.bg, LayoutOrder = i, Parent = row }, { corner(16), stroke(color, 3) })
		label({ Text = def.icon, Size = UDim2.new(1, 0, 0, 70), Position = UDim2.new(0, 0, 0, 6), MaxTextSize = 60, Parent = card })
		label({ Text = Catalog.Name(info.id, State.Lang()), Size = UDim2.new(1, -12, 0, 44), Position = UDim2.new(0, 6, 0, 78), TextWrapped = true, MaxTextSize = 20, Parent = card })
		if isOwned then
			-- Freigeschaltet: läuft automatisch im Park (alle gleichzeitig)
			label({ Text = State.T("mascot_active"), Size = UDim2.new(1, -12, 0, 30), Position = UDim2.new(0, 6, 0, 128), TextColor3 = COLORS.green, MaxTextSize = 20, Parent = card })
			label({ Text = State.T("mascot_quiz_hint"), Size = UDim2.new(1, -16, 0, 60), Position = UDim2.new(0, 8, 1, -12), AnchorPoint = Vector2.new(0, 1), TextWrapped = true, TextColor3 = COLORS.muted, MaxTextSize = 15, Parent = card })
		else
			local levelOk = level >= info.level
			label({
				Text = (levelOk and "✅ " or "🔒 ") .. State.T("mascot_need_level", info.level),
				Size = UDim2.new(1, -12, 0, 26), Position = UDim2.new(0, 6, 0, 124),
				TextColor3 = levelOk and COLORS.green or COLORS.red, MaxTextSize = 16, Parent = card,
			})
			local coinText = (info.coins > 0) and ("🪙 " .. State.Num(info.coins)) or State.T("mascot_free")
			local unlockButton = button({
				Parent = card, Text = coinText, Size = UDim2.new(1, -20, 0, 50),
				Position = UDim2.new(0, 10, 1, info.robux and -68 or -10), AnchorPoint = Vector2.new(0, 1),
				Color = levelOk and COLORS.orange or COLORS.grey, TextColor = levelOk and Color3.fromRGB(255, 255, 255) or COLORS.text,
			}, function()
				act(function()
					Remotes.Get("MascotUnlock"):InvokeServer(info.id, false)
				end)
			end)
			unlockButton.AutoButtonColor = levelOk
			if info.robux then
				button({ Parent = card, Text = "⚡ " .. info.robux .. " R$", Size = UDim2.new(1, -20, 0, 50), Position = UDim2.new(0, 10, 1, -10), AnchorPoint = Vector2.new(0, 1), Color = COLORS.green }, function()
					act(function()
						Remotes.Get("MascotUnlock"):InvokeServer(info.id, true)
					end)
				end)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Maskottchen-Quiz: Frage mit 4 großen Antwort-Knöpfen (handyfreundlich)
---------------------------------------------------------------------------
local quizPanel

local function closeQuiz()
	if quizPanel then
		quizPanel:Destroy()
		quizPanel = nil
	end
end

local REWARD_TEXT = {
	BalloonStall = "quiz_reward_balloon",
	CottonCandy = "quiz_reward_candy",
}

function UI.ShowQuiz(q)
	closeQuiz()
	if type(q) ~= "table" or type(q.choices) ~= "table" then
		return
	end
	local def = Catalog.Get(q.mascot or "")
	quizPanel = panel({ Name = "Quiz", Size = UDim2.new(0, 640, 0, 380), Position = UDim2.new(0.5, 0, 0.55, 0), Parent = gui, StrokeColor = COLORS.yellow })
	local who = def and (def.icon .. " " .. Catalog.Name(q.mascot, State.Lang())) or "🧸"
	label({ Text = who .. " " .. State.T("quiz_asks"), Size = UDim2.new(1, -80, 0, 34), Position = UDim2.new(0, 16, 0, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 22, Parent = quizPanel })
	button({ Parent = quizPanel, Text = "✖", Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(1, -10, 0, 8), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red }, closeQuiz)
	local question = label({
		Text = ((q.kind == "math") and "🧮 " or "✏️ ") .. tostring(q.question),
		Size = UDim2.new(1, -32, 0, 70), Position = UDim2.new(0, 16, 0, 52), TextWrapped = true, MaxTextSize = 34, Parent = quizPanel,
	})
	local grid = create("Frame", { Size = UDim2.new(1, -32, 0, 200), Position = UDim2.new(0, 16, 0, 132), BackgroundTransparency = 1, Parent = quizPanel }, {
		create("UIGridLayout", { CellSize = UDim2.new(0.5, -8, 0, 92), CellPadding = UDim2.new(0, 16, 0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local colors = { COLORS.blue, COLORS.pink, COLORS.green, COLORS.orange }
	local buttons = {}
	local answered = false
	local thisPanel = quizPanel
	for i, choice in ipairs(q.choices) do
		buttons[i] = button({ Parent = grid, Text = tostring(choice), Color = colors[i] or COLORS.blue, LayoutOrder = i, MaxTextSize = 34, Radius = 18 }, function()
			if answered then
				return
			end
			answered = true
			local ok, result = pcall(function()
				return Remotes.Get("QuizAnswer"):InvokeServer(i)
			end)
			if quizPanel ~= thisPanel then
				return
			end
			for j, b in ipairs(buttons) do
				b.AutoButtonColor = false
				if j ~= i then
					b.BackgroundTransparency = 0.5
				end
			end
			if not ok or type(result) ~= "table" then
				question.Text = State.T("quiz_expired")
			elseif result.correct then
				buttons[i].BackgroundColor3 = COLORS.green
				buttons[i].BackgroundTransparency = 0
				local gift
				if result.reward == "coins" then
					gift = State.T("quiz_reward_coins", result.amount or 0)
				else
					gift = State.T(REWARD_TEXT[result.reward] or "quiz_reward_coins", result.amount or 0)
				end
				question.Text = State.T("quiz_correct", gift)
				Audio.Play2D("level_up")
			else
				buttons[i].BackgroundColor3 = COLORS.red
				buttons[i].BackgroundTransparency = 0
				for j, b in ipairs(buttons) do
					if b.Text == result.answer then
						b.BackgroundTransparency = 0
						b.BackgroundColor3 = COLORS.green
						buttons[j] = b
					end
				end
				question.Text = State.T("quiz_wrong", tostring(result.answer))
				Audio.Play2D("ui_error")
			end
			task.delay(3, function()
				if quizPanel == thisPanel then
					closeQuiz()
				end
			end)
		end)
	end
end

---------------------------------------------------------------------------
-- Wohlfühl-Fenster: woraus sich 💚 zusammensetzt + Fortschrittsbalken für Deko
---------------------------------------------------------------------------
local wellPanel

function UI.OpenWellbeing()
	UI.CloseAll()
	local plotModel = State.MyPlot()
	if not plotModel then
		UI.Toast(State.T("help_wellbeing"), COLORS.green)
		return
	end
	wellPanel = panel({ Name = "Wellbeing", Size = UDim2.new(0, 520, 0, 420), Parent = gui, StrokeColor = COLORS.green })
	local thisPanel = wellPanel
	label({ Text = "💚 " .. State.T("wb_title"), Size = UDim2.new(1, -80, 0, 40), Position = UDim2.new(0, 16, 0, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 28, Parent = wellPanel })
	button({ Parent = wellPanel, Text = "✖", Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red }, function()
		wellPanel:Destroy()
		wellPanel = nil
	end)
	local function bar(y, color)
		local track = create("Frame", { Size = UDim2.new(1, -32, 0, 22), Position = UDim2.new(0, 16, 0, y), BackgroundColor3 = Color3.fromRGB(230, 225, 240), Parent = wellPanel }, { corner(11) })
		local fill = create("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = color, Parent = track }, { corner(11) })
		return fill
	end
	local total = label({ Size = UDim2.new(1, -32, 0, 30), Position = UDim2.new(0, 16, 0, 56), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 22, Parent = wellPanel })
	local totalFill = bar(90, COLORS.green)
	local decoLabel = label({ Size = UDim2.new(1, -32, 0, 26), Position = UDim2.new(0, 16, 0, 126), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 19, Parent = wellPanel })
	local decoFill = bar(156, COLORS.pink)
	local lines = {}
	for i = 1, 4 do
		lines[i] = label({ Size = UDim2.new(1, -32, 0, 26), Position = UDim2.new(0, 16, 0, 188 + (i - 1) * 30), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, Parent = wellPanel })
	end
	label({ Text = State.T("wb_tip"), Size = UDim2.new(1, -32, 0, 44), Position = UDim2.new(0, 16, 1, -12), AnchorPoint = Vector2.new(0, 1), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.muted, MaxTextSize = 15, Parent = wellPanel })
	local function ok(cond)
		return cond and "✅ " or "⚠️ "
	end
	task.spawn(function()
		while wellPanel == thisPanel and thisPanel.Parent do
			local well = plotModel:GetAttribute("Wellbeing") or 0
			local deco = plotModel:GetAttribute("WbDeco") or 0
			local target = math.max(1, plotModel:GetAttribute("WbDecoTarget") or 1)
			local litterCount = plotModel:GetAttribute("Litter") or 0
			local hired = plotModel:GetAttribute("WbJanitors") or 0
			local needed = plotModel:GetAttribute("WbJanitorsNeeded") or 0
			local toilets = plotModel:GetAttribute("WbToilets") or 0
			local bins = plotModel:GetAttribute("WbBins") or 0
			total.Text = State.T("wb_total", well)
			totalFill.Size = UDim2.new(math.clamp(well / 100, 0, 1), 0, 1, 0)
			decoLabel.Text = State.T("wb_deco", math.min(deco, target), target, math.floor(math.min(1, deco / target) * Config.WELLBEING_DECO_MAX + 0.5), Config.WELLBEING_DECO_MAX)
			decoFill.Size = UDim2.new(math.clamp(deco / target, 0, 1), 0, 1, 0)
			lines[1].Text = ok(litterCount == 0) .. State.T("wb_litter", litterCount, litterCount * Config.LITTER_WELLBEING)
			lines[2].Text = ok(hired >= needed) .. State.T("wb_janitors", hired, needed)
			lines[3].Text = ok(toilets > 0) .. State.T("wb_toilets", toilets)
			lines[4].Text = ok(bins > 0) .. State.T("wb_bins", bins)
			task.wait(0.5)
		end
	end)
end

function UI.OpenWelcome()
	UI.CloseAll()
	if helpPanel then
		helpPanel:Destroy()
	end
	helpPanel = panel({ Name = "Welcome", Size = UDim2.new(0, 620, 0, 430), Parent = gui, StrokeColor = COLORS.pink })
	label({ Text = "🎡 " .. State.T("welcome_title"), Size = UDim2.new(1, -30, 0, 44), Position = UDim2.new(0, 15, 0, 12), MaxTextSize = 30, Parent = helpPanel })
	local list = create("Frame", { Size = UDim2.new(1, -32, 1, -140), Position = UDim2.new(0, 16, 0, 64), BackgroundTransparency = 1, Parent = helpPanel }, {
		create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, key in ipairs({ "welcome_coins", "welcome_stars", "welcome_special", "welcome_start" }) do
		local row = create("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = COLORS.bg, LayoutOrder = i, Parent = list }, { corner(10) })
		label({ Text = State.T(key), Size = UDim2.new(1, -16, 1, -6), Position = UDim2.new(0, 8, 0, 3), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, Parent = row })
	end
	local go = button({ Parent = helpPanel, Size = UDim2.new(0, 220, 0, 54), Position = UDim2.new(0.5, 0, 1, -16), AnchorPoint = Vector2.new(0.5, 1), Color = COLORS.green }, function()
		helpPanel:Destroy()
		helpPanel = nil
	end)
	go.Text = "🚀 " .. State.T("lets_go")
end

function UI.OpenHelp()
	UI.CloseAll()
	if helpPanel then
		helpPanel:Destroy()
	end
	helpPanel = panel({ Name = "Help", Size = UDim2.new(0, 600, 0, 440), Parent = gui, StrokeColor = COLORS.purple })
	label({ Text = "ℹ️ " .. State.T("help_title"), Size = UDim2.new(1, -70, 0, 40), Position = UDim2.new(0, 16, 0, 12), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 30, Parent = helpPanel })
	button({ Parent = helpPanel, Text = "✖", Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red }, function()
		helpPanel:Destroy()
		helpPanel = nil
	end)
	local list = create("Frame", { Size = UDim2.new(1, -32, 1, -70), Position = UDim2.new(0, 16, 0, 60), BackgroundTransparency = 1, Parent = helpPanel }, {
		create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, key in ipairs({ "help_coins", "help_special", "help_rep", "help_guests", "help_rating", "help_smileys" }) do
		local row = create("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = COLORS.bg, LayoutOrder = i, Parent = list }, { corner(10) })
		label({ Text = State.T(key), Size = UDim2.new(1, -16, 1, -6), Position = UDim2.new(0, 8, 0, 3), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, Parent = row })
	end
end

---------------------------------------------------------------------------
-- Umbenennen (Park oder Schild)
---------------------------------------------------------------------------
local renamePanel

function UI.OpenRename(kind, uid, current)
	UI.CloseAll()
	if renamePanel then
		renamePanel:Destroy()
	end
	renamePanel = panel({ Name = "Rename", Size = UDim2.new(0, 460, 0, 230), Parent = gui, StrokeColor = COLORS.pink })
	label({
		Text = "✏️ " .. State.T(kind == "park" and "rename_park" or "rename_item"),
		Size = UDim2.new(1, -20, 0, 40), Position = UDim2.new(0, 10, 0, 12), MaxTextSize = 30, Parent = renamePanel,
	})
	local box = create("TextBox", {
		Size = UDim2.new(1, -40, 0, 54),
		Position = UDim2.new(0, 20, 0, 66),
		BackgroundColor3 = COLORS.bg,
		Font = FONT,
		Text = current or "",
		PlaceholderText = State.T("rename_placeholder"),
		TextColor3 = COLORS.text,
		TextScaled = true,
		ClearTextOnFocus = false,
		Parent = renamePanel,
	}, { corner(12), stroke(COLORS.purple, 2) })
	create("UITextSizeConstraint", { MaxTextSize = 28, Parent = box })
	create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = box })
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if utf8.len(box.Text) and utf8.len(box.Text) > 30 then
			box.Text = string.sub(box.Text, 1, utf8.offset(box.Text, 31) - 1)
		end
	end)
	local function close()
		if renamePanel then
			renamePanel:Destroy()
			renamePanel = nil
		end
	end
	local cancel = button({ Parent = renamePanel, Size = UDim2.new(0, 180, 0, 54), Position = UDim2.new(0.5, -8, 1, -16), AnchorPoint = Vector2.new(1, 1), Color = COLORS.grey, TextColor = COLORS.text }, close)
	cancel.Text = State.T("cancel")
	local save = button({ Parent = renamePanel, Size = UDim2.new(0, 180, 0, 54), Position = UDim2.new(0.5, 8, 1, -16), AnchorPoint = Vector2.new(0, 1), Color = COLORS.green }, function()
		local text = box.Text
		close()
		task.spawn(function()
			local ok, result = Remotes.Get("Rename"):InvokeServer(kind, uid, text)
			if not ok and result then
				UI.Toast(State.T(result), COLORS.red)
			end
		end)
	end)
	save.Text = "✔ " .. State.T("save")
	task.defer(function()
		box:CaptureFocus()
	end)
end

function UI.RenamePark()
	local plot = State.MyPlot()
	local current = plot and plot:GetAttribute("ParkName") or ""
	UI.OpenRename("park", nil, current)
end

-- Hinweis-Schild über dem eigenen Eingang
local entranceHint
local function updateEntranceHint()
	local plot = State.MyPlot()
	local entrance = plot and plot:FindFirstChild("Entrance")
	local arch = entrance and entrance:FindFirstChild("Arch")
	if not arch then
		if entranceHint then
			entranceHint.Adornee = nil
		end
		return
	end
	if not entranceHint then
		entranceHint = create("BillboardGui", {
			Name = "EntranceHint",
			Size = UDim2.new(0, 230, 0, 40),
			StudsOffset = Vector3.new(0, 3, 0),
			MaxDistance = 70,
			AlwaysOnTop = false,
			Parent = player:WaitForChild("PlayerGui"),
		})
		local l = label({ Size = UDim2.new(1, 0, 1, 0), TextColor3 = Color3.fromRGB(255, 255, 255), TextStrokeTransparency = 0.2, Parent = entranceHint })
		bindText(l, function()
			return State.T("tap_to_rename")
		end)
	end
	entranceHint.Adornee = arch
end

---------------------------------------------------------------------------
-- Knöpfe direkt am Bau-Objekt (vor allem für Handys)
---------------------------------------------------------------------------
local ghostControls

function UI.AttachGhostControls(adornee, height)
	UI.DetachGhostControls()
	-- Runde Knöpfe am Objekt entfernt (Wunsch): Drehen/Platzieren/Fertig sitzen unten in der Bau-Leiste
	if true then
		return
	end
	ghostControls = create("BillboardGui", {
		Name = "GhostControls",
		Size = UDim2.new(0, 280, 0, 70),
		StudsOffset = Vector3.new(0, height + 2, 0),
		AlwaysOnTop = true,
		Active = true,
		Adornee = adornee,
		ResetOnSpawn = false,
		Parent = player:WaitForChild("PlayerGui"),
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local function round(text, color, order, fn)
		local b = button({ Parent = ghostControls, Text = text, Size = UDim2.new(0, 62, 0, 62), Color = color, LayoutOrder = order, Radius = 31, MaxTextSize = 30 }, fn)
		return b
	end
	round("⟲", COLORS.blue, 1, function()
		Controllers.BuildController.Rotate(-1)
	end)
	round("⟳", COLORS.blue, 2, function()
		Controllers.BuildController.Rotate(1)
	end)
	round("✔", COLORS.green, 3, function()
		Controllers.BuildController.PlaceCurrent()
	end)
	round("✖", COLORS.red, 4, function()
		Controllers.BuildController.Exit()
		UI.ToggleBuildMenu()
	end)
end

function UI.DetachGhostControls()
	if ghostControls then
		ghostControls:Destroy()
		ghostControls = nil
	end
end

---------------------------------------------------------------------------
function UI.CloseAll()
	if tuningPanel then
		tuningPanel:Destroy()
		tuningPanel = nil
	end
	if wellPanel then
		wellPanel:Destroy()
		wellPanel = nil
	end
	if mascotPanel then
		mascotPanel:Destroy()
		mascotPanel = nil
	end
	if soundPanel then
		soundPanel:Destroy()
		soundPanel = nil
	end
	if shopPanel then
		shopPanel:Destroy()
		shopPanel = nil
	end
	if helpPanel then
		helpPanel:Destroy()
		helpPanel = nil
	end
	if renamePanel then
		renamePanel:Destroy()
		renamePanel = nil
	end
	if buildPanel then
		buildPanel.Visible = false
	end
	if managePanel then
		UI.CloseManage()
	end
	if visitPanel then
		visitPanel.Visible = false
	end
end

function UI.RefreshTexts()
	for _, refresh in ipairs(textBindings) do
		refresh()
	end
	updateHud()
	if buildPanel.Visible then
		renderMenu()
	end
	UI.RefreshManage()
	renderHotbar()
end

function UI.Init(controllers)
	Controllers = controllers
	gui = create("ScreenGui", {
		Name = "ParkUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	scale = create("UIScale", { Parent = gui })
	updateScale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)

	buildHud_()
	buildBuildMenu()
	buildBuildHud()
	buildManagePanel()
	buildVisitPanel()
	buildBanner()
	buildRideHud()
	buildHotbar()
	buildBowling()
	buildKartHud()

	toastHolder = create("Frame", {
		Name = "Toasts",
		Size = UDim2.new(0, 520, 0, 220),
		Position = UDim2.new(0.5, 0, 0, 126),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	State.Changed:Connect(function(langChanged)
		if langChanged then
			UI.RefreshTexts()
		else
			updateHud()
			if buildPanel.Visible then
				renderMenu()
			end
		end
	end)
	updateHud()

	Remotes.Get("Notify").OnClientEvent:Connect(function(key, ...)
		if key == "welcome" then
			UI.OpenWelcome()
			return
		end
		if key == "land_welcome" then
			if Controllers.Land then
				Controllers.Land.OpenWelcome()
			end
			return
		end
		local text = State.T(key, ...)
		if key == "msg_pass_on" then
			text = State.T(key, State.T("pass_" .. tostring((...))))
		end
		local color = COLORS.purple
		if string.find(key, "not_enough") or key == "msg_blocked" or key == "msg_needs_rep" or key == "ride_full" then
			color = COLORS.red
		elseif key == "msg_finished" or key == "msg_visitor_paid" or key == "msg_pending" or key == "msg_special_bought" then
			color = COLORS.green
		end
		UI.Toast(text, color)
	end)
	Remotes.Get("Quiz").OnClientEvent:Connect(function(q)
		UI.ShowQuiz(q)
	end)
	Remotes.Get("OfflineReport").OnClientEvent:Connect(function(report)
		UI.ShowOfflineReport(report)
	end)

	-- Wohlfühl gestiegen (z. B. durch neue Deko)? Kurz anzeigen
	task.spawn(function()
		local last = nil
		while true do
			local plotModel = State.MyPlot()
			local well = plotModel and plotModel:GetAttribute("Wellbeing")
			if well and last and well > last then
				UI.Toast(State.T("wb_up", well - last, well), COLORS.green)
			end
			last = well
			task.wait(1)
		end
	end)
	task.spawn(function()
		while true do
			updateBanner()
			updateEntranceHint()
			UI.RefreshManage()
			task.wait(0.5)
		end
	end)
end

return UI
