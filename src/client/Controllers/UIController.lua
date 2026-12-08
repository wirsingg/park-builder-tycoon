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

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------
local gui, scale
local hud = {}
local buildPanel, buildTabs, buildList, currentCategory
local buildHud = {}
local managePanel, manageModel
local visitPanel
local banner = {}
local toastHolder
local offlinePanel
local rideHud

local function updateScale()
	local camera = workspace.CurrentCamera
	local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(size.X / 1150, size.Y / 650), 0.6, 1.25)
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
	local function pill(order, icon, color, width)
		local frame = create("Frame", {
			Size = UDim2.new(0, width or 150, 1, 0),
			BackgroundColor3 = COLORS.bg,
			LayoutOrder = order,
			Parent = bar,
		}, { corner(26), stroke(color, 3) })
		label({ Text = icon, Size = UDim2.new(0, 40, 1, -8), Position = UDim2.new(0, 6, 0, 4), Parent = frame })
		local value = label({ Text = "0", Size = UDim2.new(1, -54, 1, -12), Position = UDim2.new(0, 46, 0, 6), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
		return value
	end
	hud.coins = pill(1, "🪙", COLORS.yellow, 180)
	hud.rep = pill(2, "⭐", COLORS.orange, 130)
	hud.guests = pill(3, "🙂", COLORS.green, 120)
	hud.rating = pill(4, "🏆", COLORS.pink, 130)

	-- Hauptknöpfe rechts (frei von Joystick und Sprungtaste)
	local column = create("Frame", {
		Name = "MainButtons",
		Size = UDim2.new(0, 150, 0, 4 * 62),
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
		Remotes.Get("GoHome"):InvokeServer()
	end)
	bindText(b3, function()
		return "🏠 " .. State.T("home")
	end)
	local b4 = button({ Parent = column, Size = UDim2.new(1, 0, 0, 44), Color = COLORS.purple, LayoutOrder = 4 }, function()
		local newLang = (State.Lang() == "de") and "en" or "de"
		State.data.lang = newLang
		UI.RefreshTexts()
		Remotes.Get("SetLanguage"):InvokeServer(newLang)
	end)
	bindText(b4, function()
		return "🌐 " .. State.T("language")
	end)
end

local function updateHud()
	hud.coins.Text = State.Num(State.data.coins)
	hud.rep.Text = State.Num(State.data.reputation)
	hud.guests.Text = tostring(State.data.guests or 0)
	hud.rating.Text = tostring(State.data.rating or 0) .. "%"
end

---------------------------------------------------------------------------
-- Toasts
---------------------------------------------------------------------------
function UI.Toast(text, color)
	if not toastHolder then
		return
	end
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
-- Baumenü
---------------------------------------------------------------------------
local function canAfford(def)
	return State.data.coins >= def.cost
end

local function itemCost(itemId, def)
	if def.special and State.data.specials[itemId] and (State.data.specialPlacements[itemId] or 0) == 0 then
		return 0
	end
	return def.cost
end
UI.ItemCost = itemCost

local function fillBuildList()
	for _, child in ipairs(buildList:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local lang = State.Lang()
	for order, itemId in ipairs(Catalog.Order[currentCategory]) do
		local def = Catalog.Get(itemId)
		local locked = State.data.reputation < def.rep
		local needsPurchase = def.special and not State.data.specials[itemId]
		local cost = itemCost(itemId, def)
		local card = create("TextButton", {
			Name = itemId,
			Size = UDim2.new(0, 132, 1, -8),
			BackgroundColor3 = locked and COLORS.grey or COLORS.bg,
			AutoButtonColor = not locked,
			Text = "",
			LayoutOrder = order,
			Parent = buildList,
		}, { corner(16), stroke(def.special and COLORS.orange or COLORS.purple, 3) })
		label({ Text = def.icon, Size = UDim2.new(1, 0, 0, 52), Position = UDim2.new(0, 0, 0, 4), MaxTextSize = 44, Parent = card })
		label({ Text = Catalog.Name(itemId, lang), Size = UDim2.new(1, -8, 0, 22), Position = UDim2.new(0, 4, 0, 58), MaxTextSize = 18, Parent = card })
		local priceText
		if locked then
			priceText = "🔒 " .. State.T("needs_rep", def.rep)
		elseif needsPurchase then
			priceText = State.T("buy_robux", def.robux)
		elseif cost == 0 and def.special then
			priceText = State.T("free_place")
		else
			priceText = "🪙 " .. State.Num(cost)
		end
		label({
			Text = priceText,
			Size = UDim2.new(1, -8, 0, 22),
			Position = UDim2.new(0, 4, 0, 82),
			MaxTextSize = 18,
			TextColor3 = (not locked and not needsPurchase and not canAfford({ cost = cost })) and COLORS.red or COLORS.text,
			Parent = card,
		})
		label({
			Text = "⏱ " .. Localization.ShortDuration(def.buildTime, lang),
			Size = UDim2.new(1, -8, 0, 18),
			Position = UDim2.new(0, 4, 0, 106),
			MaxTextSize = 15,
			TextColor3 = COLORS.muted,
			Parent = card,
		})
		card.Activated:Connect(function()
			if locked then
				UI.Toast(State.T("msg_needs_rep", def.rep), COLORS.red)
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
end

local function selectCategory(category)
	currentCategory = category
	for name, tab in pairs(buildTabs) do
		tab.BackgroundColor3 = (name == category) and COLORS.pink or COLORS.purple
	end
	fillBuildList()
end

local function buildBuildMenu()
	buildPanel = panel({
		Name = "BuildMenu",
		Size = UDim2.new(0, 760, 0, 230),
		Position = UDim2.new(0.5, 0, 1, -10),
		AnchorPoint = Vector2.new(0.5, 1),
		Visible = false,
		Parent = gui,
	})
	local tabs = create("Frame", {
		Size = UDim2.new(1, -70, 0, 42),
		Position = UDim2.new(0, 10, 0, 10),
		BackgroundTransparency = 1,
		Parent = buildPanel,
	}, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	buildTabs = {}
	for i, category in ipairs(Catalog.Categories) do
		local tab = button({ Parent = tabs, Size = UDim2.new(0, 160, 1, 0), Color = COLORS.purple, LayoutOrder = i }, function()
			selectCategory(category)
		end)
		bindText(tab, function()
			return State.T("cat_" .. category)
		end)
		buildTabs[category] = tab
	end
	button({
		Parent = buildPanel, Text = "✖", Size = UDim2.new(0, 46, 0, 42),
		Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = COLORS.red,
	}, function()
		UI.CloseBuildMenu()
	end)
	local demolish = button({
		Parent = buildPanel, Size = UDim2.new(0, 150, 0, 34),
		Position = UDim2.new(1, -62, 0, 14), AnchorPoint = Vector2.new(1, 0), Color = COLORS.orange, MaxTextSize = 18,
	}, function()
		UI.CloseBuildMenu()
		Controllers.BuildController.EnterDemolish()
	end)
	bindText(demolish, function()
		return "🗑 " .. State.T("demolish")
	end)
	buildList = create("ScrollingFrame", {
		Size = UDim2.new(1, -20, 1, -66),
		Position = UDim2.new(0, 10, 0, 58),
		BackgroundTransparency = 1,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		Parent = buildPanel,
	}, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }),
	})
	currentCategory = "ride"
end

function UI.ToggleBuildMenu()
	if buildPanel.Visible then
		UI.CloseBuildMenu()
	else
		UI.CloseAll()
		Controllers.BuildController.Exit()
		buildPanel.Visible = true
		selectCategory(currentCategory)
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
	buildHud.rotate.Visible = not demolish
	buildHud.place.Visible = not demolish
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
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
		Size = UDim2.new(0, 340, 0, 300),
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

	local ticketFrame = create("Frame", { Size = UDim2.new(1, -28, 0, 80), Position = UDim2.new(0, 14, 0, 86), BackgroundTransparency = 1, Parent = managePanel })
	manageWidgets.ticketFrame = ticketFrame
	local ticketLabel = label({ Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, Parent = ticketFrame })
	bindText(ticketLabel, function()
		return "🎟️ " .. State.T("ticket_price")
	end)
	manageWidgets.ticketValue = label({ Size = UDim2.new(0, 120, 0, 44), Position = UDim2.new(0.5, 0, 0, 30), AnchorPoint = Vector2.new(0.5, 0), Parent = ticketFrame })
	local function changeTicket(delta)
		if not manageModel then
			return
		end
		local uid = manageModel:GetAttribute("Uid")
		local def = Catalog.Get(manageModel:GetAttribute("ItemId"))
		local current = manageModel:GetAttribute("Ticket")
		if current == nil or current < 0 then
			current = def.ticket
		end
		local newPrice = math.clamp(current + delta, 0, def.ticket * Config.TICKET_MAX_FACTOR)
		task.spawn(function()
			Remotes.Get("SetTicket"):InvokeServer(uid, newPrice)
			task.wait(0.2)
			UI.RefreshManage()
		end)
	end
	button({ Parent = ticketFrame, Text = "−5", Size = UDim2.new(0, 60, 0, 44), Position = UDim2.new(0, 0, 0, 30), Color = COLORS.orange }, function()
		changeTicket(-5)
	end)
	button({ Parent = ticketFrame, Text = "+5", Size = UDim2.new(0, 60, 0, 44), Position = UDim2.new(1, 0, 0, 30), AnchorPoint = Vector2.new(1, 0), Color = COLORS.green }, function()
		changeTicket(5)
	end)

	manageWidgets.finish = button({ Parent = managePanel, Size = UDim2.new(1, -28, 0, 46), Position = UDim2.new(0, 14, 1, -112), Color = COLORS.orange }, function()
		if manageModel then
			local uid = manageModel:GetAttribute("Uid")
			task.spawn(function()
				Remotes.Get("InstantFinish"):InvokeServer(uid)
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
		manageWidgets.finish.Text = "⚡ " .. State.T("instant_finish", tier.robux)
	else
		manageWidgets.status.Text = "✅ " .. State.T("open")
	end
	manageWidgets.finish.Visible = building
	manageWidgets.ticketFrame.Visible = def.category == "ride" and not building
	if def.category == "ride" then
		local ticket = manageModel:GetAttribute("Ticket")
		if ticket == nil or ticket < 0 then
			ticket = def.ticket
		end
		manageWidgets.ticketValue.Text = (ticket == 0) and State.T("free_ride") or ("🪙 " .. ticket)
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
				local name = plotModel:GetAttribute("OwnerName") or "?"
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
		Size = UDim2.new(0, 420, 0, 44),
		Position = UDim2.new(0.5, 0, 0, 66),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = COLORS.purple,
		Visible = false,
		Parent = gui,
	}, { corner(22) })
	banner.frame = frame
	banner.label = label({ Size = UDim2.new(1, -170, 1, -10), Position = UDim2.new(0, 14, 0, 5), TextColor3 = Color3.fromRGB(255, 255, 255), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
	banner.fav = button({ Parent = frame, Size = UDim2.new(0, 150, 1, -8), Position = UDim2.new(1, -4, 0, 4), AnchorPoint = Vector2.new(1, 0), Color = COLORS.yellow, TextColor = COLORS.text, MaxTextSize = 18 }, function()
		if banner.ownerId then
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
			local floor = plotModel:FindFirstChild("Floor")
			if floor and (plotModel:GetAttribute("OwnerUserId") or 0) ~= 0 then
				local p = floor.CFrame:PointToObjectSpace(root.Position)
				if math.abs(p.X) <= half and math.abs(p.Z) <= half then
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
	if ownerId == player.UserId then
		banner.label.Text = "🎪 " .. State.T("your_park")
		banner.fav.Visible = false
	else
		banner.label.Text = "🎪 " .. State.T("park_of", found:GetAttribute("OwnerName") or "?")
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
		Size = UDim2.new(0, 170, 0, 54),
		Position = UDim2.new(1, -10, 0.45, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	local cam = button({ Parent = rideHud, Size = UDim2.new(1, 0, 1, 0), Color = COLORS.purple }, function()
		Controllers.RideController.ToggleCamera()
	end)
	bindText(cam, function()
		return "📷 " .. State.T("ride_camera")
	end)
end

function UI.SetRiding(riding)
	rideHud.Visible = riding
	hud.column.Visible = not riding and not buildHud.frame.Visible
end

---------------------------------------------------------------------------
function UI.CloseAll()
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
		fillBuildList()
	end
	UI.RefreshManage()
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

	toastHolder = create("Frame", {
		Name = "Toasts",
		Size = UDim2.new(0, 520, 0, 220),
		Position = UDim2.new(0.5, 0, 0, 118),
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
				fillBuildList()
			end
		end
	end)
	updateHud()

	Remotes.Get("Notify").OnClientEvent:Connect(function(key, ...)
		local text = State.T(key, ...)
		local color = COLORS.purple
		if string.find(key, "not_enough") or key == "msg_blocked" or key == "msg_needs_rep" or key == "ride_full" then
			color = COLORS.red
		elseif key == "msg_finished" or key == "msg_visitor_paid" or key == "msg_pending" or key == "msg_special_bought" then
			color = COLORS.green
		end
		UI.Toast(text, color)
	end)
	Remotes.Get("OfflineReport").OnClientEvent:Connect(function(report)
		UI.ShowOfflineReport(report)
	end)

	task.spawn(function()
		while true do
			updateBanner()
			UI.RefreshManage()
			task.wait(0.5)
		end
	end)
end

return UI
