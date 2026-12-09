--[[
	Essens- und Getränkestände für echte Spieler:
	"Kaufen"-Knopf an der Theke -> Spieler bekommt Essen als Werkzeug in die Hand und kann es essen.
	Besucher zahlen den Standpreis an den Parkbesitzer, der Besitzer isst im eigenen Park gratis.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Audio = require(Shared.Audio)

local StallService = {}

local Services
local MAX_FOOD = 2 -- eine Sache pro Hand
local SIZZLE = { SnackStall = true, Burger = true, Currywurst = true, Pizza = true }
local BITES = 3
-- Sachen mit anderer Anzahl "Bissen" (Luftballon: einmal antippen = loslassen)
local BITES_OF = { BalloonStall = 1, CottonCandy = 4 }
local NO_LITTER = { BalloonStall = true }
local BALLOON_COLORS = {
	Color3.fromRGB(239, 71, 76), Color3.fromRGB(255, 214, 72), Color3.fromRGB(66, 150, 245),
	Color3.fromRGB(150, 220, 90), Color3.fromRGB(255, 130, 190), Color3.fromRGB(160, 100, 230),
}

local function bitesOf(id)
	return BITES_OF[id] or BITES
end

local function newPart(parent, props)
	local p = Instance.new("Part")
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Massless = true
	if props.Shape then
		p.Shape = props.Shape
	end
	for k, v in pairs(props) do
		if k ~= "Shape" then
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function weld(handle, part)
	local w = Instance.new("Weld")
	w.Part0 = handle
	w.Part1 = part
	w.C0 = handle.CFrame:Inverse() * part.CFrame
	w.Parent = part
end

-- Unsichtbarer Griff im Ursprung (lokale Y-Achse = oben), sichtbare Teile werden angeschweißt
local function makeHandle(tool)
	return newPart(tool, { Name = "Handle", Size = Vector3.new(0.4, 0.4, 0.4), Transparency = 1, CFrame = CFrame.new() })
end

local function upCylinder(tool, handle, y, length, diameter, color, extra)
	local props = {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(length, diameter, diameter),
		CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
	}
	for k, v in pairs(extra or {}) do
		props[k] = v
	end
	local p = newPart(tool, props)
	weld(handle, p)
	return p
end

local function ballAt(tool, handle, pos, diameter, color)
	local p = newPart(tool, { Shape = Enum.PartType.Ball, Size = Vector3.new(diameter, diameter, diameter), CFrame = CFrame.new(pos), Color = color })
	weld(handle, p)
	return p
end

-- Essen-Modelle
local FOOD = {
	SnackStall = function(tool)
		local handle = makeHandle(tool)
		local box = newPart(tool, { Size = Vector3.new(0.8, 0.9, 0.5), CFrame = CFrame.new(0, 0.3, 0), Color = Color3.fromRGB(239, 71, 76) })
		weld(handle, box)
		for i = 0, 3 do
			local stick = newPart(tool, {
				Size = Vector3.new(0.15, 0.7, 0.15),
				Color = Color3.fromRGB(255, 214, 72),
				CFrame = CFrame.new(-0.27 + i * 0.18, 0.9, 0) * CFrame.Angles(0, 0, math.rad((i - 1.5) * 8)),
			})
			weld(handle, stick)
		end
		return "🍟"
	end,
	IceCream = function(tool)
		local handle = makeHandle(tool)
		upCylinder(tool, handle, 0.2, 1, 0.45, Color3.fromRGB(210, 160, 100))
		ballAt(tool, handle, Vector3.new(0, 0.95, 0), 0.7, Color3.fromRGB(255, 160, 205))
		ballAt(tool, handle, Vector3.new(0, 1.4, 0), 0.55, Color3.fromRGB(255, 240, 210))
		return "🍦"
	end,
	Lemonade = function(tool)
		local handle = makeHandle(tool)
		upCylinder(tool, handle, 0.3, 1, 0.6, Color3.fromRGB(255, 230, 100), { Transparency = 0.15 })
		local straw = newPart(tool, {
			Size = Vector3.new(0.1, 0.8, 0.1),
			Color = Color3.fromRGB(255, 110, 170),
			CFrame = CFrame.new(0.1, 1, 0) * CFrame.Angles(0, 0, math.rad(-12)),
		})
		weld(handle, straw)
		ballAt(tool, handle, Vector3.new(-0.3, 0.8, 0), 0.35, Color3.fromRGB(150, 220, 90))
		return "🍋"
	end,
	Burger = function(tool)
		local handle = makeHandle(tool)
		upCylinder(tool, handle, 0.15, 0.25, 0.9, Color3.fromRGB(210, 150, 80))
		upCylinder(tool, handle, 0.33, 0.12, 0.95, Color3.fromRGB(90, 190, 80))
		upCylinder(tool, handle, 0.48, 0.2, 0.9, Color3.fromRGB(120, 70, 40))
		upCylinder(tool, handle, 0.62, 0.08, 0.95, Color3.fromRGB(255, 210, 60))
		ballAt(tool, handle, Vector3.new(0, 0.8, 0), 0.9, Color3.fromRGB(215, 155, 85))
		return "🍔"
	end,
	Currywurst = function(tool)
		local handle = makeHandle(tool)
		local tray = newPart(tool, { Size = Vector3.new(1, 0.25, 0.6), CFrame = CFrame.new(0, 0.2, 0), Color = Color3.fromRGB(250, 250, 250) })
		weld(handle, tray)
		for i = 0, 3 do
			local piece = newPart(tool, { Size = Vector3.new(0.2, 0.2, 0.4), CFrame = CFrame.new(-0.33 + i * 0.22, 0.4, 0), Color = Color3.fromRGB(150, 85, 50) })
			weld(handle, piece)
		end
		local sauce = newPart(tool, { Size = Vector3.new(0.9, 0.06, 0.35), CFrame = CFrame.new(0, 0.52, 0), Color = Color3.fromRGB(200, 50, 20) })
		weld(handle, sauce)
		local fork = newPart(tool, { Size = Vector3.new(0.05, 0.5, 0.05), CFrame = CFrame.new(0.3, 0.7, 0) * CFrame.Angles(0, 0, math.rad(-20)), Color = Color3.fromRGB(240, 70, 70) })
		weld(handle, fork)
		return "🌭"
	end,
	Pizza = function(tool)
		local handle = makeHandle(tool)
		local slice = newPart(tool, { Size = Vector3.new(0.8, 1.1, 0.12), CFrame = CFrame.new(0, 0.6, 0), Color = Color3.fromRGB(255, 205, 90) })
		weld(handle, slice)
		local crust = newPart(tool, { Size = Vector3.new(0.85, 0.18, 0.2), CFrame = CFrame.new(0, 1.15, 0), Color = Color3.fromRGB(200, 140, 70) })
		weld(handle, crust)
		ballAt(tool, handle, Vector3.new(-0.15, 0.7, -0.07), 0.2, Color3.fromRGB(210, 50, 40))
		ballAt(tool, handle, Vector3.new(0.15, 0.45, -0.07), 0.2, Color3.fromRGB(210, 50, 40))
		return "🍕"
	end,
	Popcorn = function(tool)
		local handle = makeHandle(tool)
		upCylinder(tool, handle, 0.4, 0.9, 0.7, Color3.fromRGB(239, 71, 76))
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			ballAt(tool, handle, Vector3.new(math.cos(a) * 0.2, 0.95 + (i % 2) * 0.1, math.sin(a) * 0.2), 0.3, Color3.fromRGB(255, 245, 215))
		end
		return "🍿"
	end,
	Donut = function(tool)
		local handle = makeHandle(tool)
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			ballAt(tool, handle, Vector3.new(math.cos(a) * 0.3, 0.6 + math.sin(a) * 0.3, 0), 0.32, (i % 2 == 0) and Color3.fromRGB(255, 130, 190) or Color3.fromRGB(205, 150, 90))
		end
		return "🍩"
	end,
	Cafe = function(tool)
		local handle = makeHandle(tool)
		upCylinder(tool, handle, 0.35, 0.7, 0.65, Color3.fromRGB(250, 250, 250))
		upCylinder(tool, handle, 0.71, 0.05, 0.55, Color3.fromRGB(120, 75, 45))
		local grip = newPart(tool, { Size = Vector3.new(0.12, 0.4, 0.3), CFrame = CFrame.new(0.4, 0.4, 0), Color = Color3.fromRGB(250, 250, 250) })
		weld(handle, grip)
		ballAt(tool, handle, Vector3.new(0, 0.95, 0), 0.25, Color3.fromRGB(255, 255, 255))
		return "☕"
	end,
	Restaurant = function(tool)
		local handle = makeHandle(tool)
		upCylinder(tool, handle, 0.2, 0.1, 1.2, Color3.fromRGB(250, 250, 250))
		ballAt(tool, handle, Vector3.new(0, 0.4, 0), 0.75, Color3.fromRGB(255, 220, 120))
		ballAt(tool, handle, Vector3.new(0, 0.6, 0), 0.45, Color3.fromRGB(210, 50, 40))
		ballAt(tool, handle, Vector3.new(0.15, 0.75, 0.1), 0.2, Color3.fromRGB(120, 70, 40))
		return "🍝"
	end,
	BalloonStall = function(tool)
		local handle = makeHandle(tool)
		-- Schnur nach oben, Ballon schwebt über dem Kopf
		local cord = newPart(tool, { Name = "String", Size = Vector3.new(0.06, 4.6, 0.06), CFrame = CFrame.new(0, 2.3, 0), Color = Color3.fromRGB(250, 250, 250) })
		weld(handle, cord)
		local balloon = ballAt(tool, handle, Vector3.new(0, 5.4, 0), 1.8, BALLOON_COLORS[math.random(1, #BALLOON_COLORS)])
		balloon.Name = "Balloon"
		local knot = newPart(tool, { Size = Vector3.new(0.3, 0.3, 0.3), CFrame = CFrame.new(0, 4.5, 0), Color = balloon.Color })
		weld(handle, knot)
		return "🎈"
	end,
	CottonCandy = function(tool)
		local handle = makeHandle(tool)
		local stick = newPart(tool, { Size = Vector3.new(0.12, 1.2, 0.12), CFrame = CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(250, 250, 250) })
		weld(handle, stick)
		ballAt(tool, handle, Vector3.new(0, 1.5, 0), 1.2, Color3.fromRGB(255, 170, 215))
		ballAt(tool, handle, Vector3.new(0.3, 1.8, 0.1), 0.8, Color3.fromRGB(255, 190, 225))
		ballAt(tool, handle, Vector3.new(-0.3, 1.75, -0.1), 0.8, Color3.fromRGB(200, 170, 255))
		return "🍭"
	end,
	Milkshake = function(tool)
		local handle = makeHandle(tool)
		upCylinder(tool, handle, 0.35, 1, 0.6, Color3.fromRGB(255, 160, 205))
		ballAt(tool, handle, Vector3.new(0, 0.9, 0), 0.6, Color3.fromRGB(255, 255, 255))
		ballAt(tool, handle, Vector3.new(0, 1.2, 0), 0.2, Color3.fromRGB(220, 40, 60))
		local straw = newPart(tool, { Size = Vector3.new(0.08, 0.8, 0.08), CFrame = CFrame.new(0.12, 1.15, 0) * CFrame.Angles(0, 0, math.rad(-12)), Color = Color3.fromRGB(255, 214, 72) })
		weld(handle, straw)
		return "🥤"
	end,
}

local function bubble(character, text)
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(2, 0, 2, 0)
	bb.StudsOffset = Vector3.new(0, 2.4, 0)
	bb.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.TextScaled = true
	label.Text = text
	label.Parent = bb
	bb.Parent = head
	task.delay(1.5, function()
		bb:Destroy()
	end)
end

-- Inventar: [player] = { [1] = rechte Hand, [2] = linke Hand } mit { id, bites, model }
local inventory = {}

local HANDS = {
	{ "RightHand", "Right Arm" },
	{ "LeftHand", "Left Arm" },
}

local function sendInventory(player)
	local list = {}
	local inv = inventory[player] or {}
	for slot = 1, MAX_FOOD do
		local item = inv[slot]
		if item then
			list[slot] = { id = item.id, bites = item.bites, maxBites = bitesOf(item.id) }
		end
	end
	Remotes.Get("Inventory"):FireClient(player, list)
end

local function findHand(character, slot)
	for _, name in ipairs(HANDS[slot]) do
		local hand = character:FindFirstChild(name)
		if hand then
			return hand
		end
	end
	return nil
end

-- Essen als Modell an die Hand schweißen
local function attachFood(character, slot, itemId)
	local builder = FOOD[itemId]
	local hand = findHand(character, slot)
	if not builder or not hand then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "HeldFood" .. slot
	builder(model)
	local handle = model:FindFirstChild("Handle")
	model.PrimaryPart = handle
	local w = Instance.new("Weld")
	w.Part0 = hand
	w.Part1 = handle
	-- etwas unterhalb und vor der Hand, aufrecht
	w.C0 = CFrame.new(0, -hand.Size.Y / 2 - 0.1, -0.35)
	w.Parent = handle
	model.Parent = character
	return model
end

local function clearInventory(player)
	local inv = inventory[player]
	if inv then
		for _, item in pairs(inv) do
			if item.model then
				item.model:Destroy()
			end
		end
	end
	inventory[player] = {}
end

function StallService.Eat(player, slot)
	local inv = inventory[player]
	local item = inv and type(slot) == "number" and inv[slot]
	if not item or item.busy then
		return false
	end
	item.busy = true
	if item.id == "BalloonStall" then
		-- Luftballon loslassen: steigt langsam in den Himmel
		inv[slot] = nil
		local model = item.model
		if model then
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("Weld") and d.Part0 and d.Part0.Parent ~= model then
					d:Destroy()
				end
			end
			local handle = model:FindFirstChild("Handle")
			if handle then
				handle.Anchored = true
				local start = handle.CFrame
				task.spawn(function()
					for i = 1, 120 do
						if not handle.Parent then
							break
						end
						handle.CFrame = start * CFrame.new(math.sin(i / 8) * 0.8, i * 0.35, 0)
						task.wait(1 / 30)
					end
					model:Destroy()
				end)
			end
			model.Parent = workspace
		end
		bubble(player.Character, "🎈")
		Services.EconomyService.Notify(player, "msg_balloon_away")
		sendInventory(player)
		return true
	end
	item.bites = item.bites - 1
	bubble(player.Character, (item.bites > 0) and "😋" or "😄")
	local itemDef = Catalog.Get(item.id)
	local head = player.Character and player.Character:FindFirstChild("Head")
	Audio.PlayAt((itemDef and itemDef.need == "drink") and "drink_slurp" or "eat_bite", head)
	if item.bites <= 0 then
		task.delay(0.9, function()
			Audio.PlayAt("eat_finish", head)
		end)
	end
	if item.bites <= 0 then
		if item.model then
			item.model:Destroy()
		end
		inv[slot] = nil
		Services.EconomyService.Notify(player, "msg_yum")
		if not NO_LITTER[item.id] then
			task.delay(1.5, function()
				Services.LitterService.PlayerFinished(player)
			end)
		end
	else
		task.delay(0.6, function()
			item.busy = false
		end)
	end
	sendInventory(player)
	return true
end

function StallService.Buy(player, plot, entry)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or not entry.model.Parent then
		return
	end
	local inv = inventory[player] or {}
	inventory[player] = inv
	local freeSlot = nil
	for slot = 1, MAX_FOOD do
		if not inv[slot] then
			freeSlot = slot
			break
		end
	end
	if not freeSlot then
		Services.EconomyService.Notify(player, "msg_hands_full")
		return
	end
	local def = Catalog.Get(entry.data.id)
	local price = (plot.ownerUserId == player.UserId) and 0 or Catalog.PriceOf(entry.data)
	if price > 0 then
		if not Services.EconomyService.TrySpend(player, price) then
			Services.EconomyService.Notify(player, "msg_not_enough_coins")
			return
		end
		Services.EconomyService.CreditOwner(plot, price, true)
	end
	inv[freeSlot] = {
		id = entry.data.id,
		bites = bitesOf(entry.data.id),
		model = attachFood(character, freeSlot, entry.data.id),
	}
	sendInventory(player)
	Audio.PlayAt("cash_register", entry.model:FindFirstChild("Counter") or entry.model)
	Services.EconomyService.Notify(player, "msg_bought_food")
end

-- Geschenk in eine freie Hand legen (z. B. Quiz-Belohnung). Gibt false zurück, wenn beide Hände voll sind.
function StallService.FreeHands(player)
	local inv = inventory[player] or {}
	local n = 0
	for slot = 1, MAX_FOOD do
		if not inv[slot] then
			n = n + 1
		end
	end
	return n
end

function StallService.GiveItem(player, itemId)
	local character = player.Character
	if not character or not FOOD[itemId] then
		return false
	end
	local inv = inventory[player] or {}
	inventory[player] = inv
	for slot = 1, MAX_FOOD do
		if not inv[slot] then
			inv[slot] = { id = itemId, bites = bitesOf(itemId), model = attachFood(character, slot, itemId) }
			sendInventory(player)
			return true
		end
	end
	return false
end

local function simplePrompt(parent, name, textKey, icon, distance)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = icon
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = distance or 10
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("TextKey", textKey)
	prompt.Parent = parent
	return prompt
end

-- Verkäufer hinter die Theke stellen
local function addVendor(entry, def)
	if def.noVendor then
		return
	end
	local floor = entry.model:FindFirstChild("StallFloor")
	if not floor then
		return
	end
	local ok, vendor = pcall(Services.GuestService.CreateVendor)
	if not ok or not vendor then
		return
	end
	local root = vendor.PrimaryPart
	local humanoid = vendor:FindFirstChildOfClass("Humanoid")
	local height = (humanoid and humanoid.HipHeight or 2) + (root and root.Size.Y / 2 or 1)
	local floorTop = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)
	-- Blick nach vorne (lokale +Z der Bude)
	vendor:PivotTo(floorTop * CFrame.new(0, height, -0.6) * CFrame.Angles(0, math.pi, 0))
	vendor.Parent = entry.model
	Services.GuestService.AnimateIdle(vendor)
end

function StallService.Register(plot, entry)
	local model = entry.model
	local def = Catalog.Get(entry.data.id)

	if FOOD[entry.data.id] then
		local counter = model:FindFirstChild("Counter")
		if counter then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "StallPrompt"
			prompt.ActionText = def.icon
			prompt.ObjectText = def.icon .. " " .. def.name.de
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("ItemId", entry.data.id)
			prompt:SetAttribute("Owner", plot.ownerUserId)
			prompt:SetAttribute("Price", Catalog.PriceOf(entry.data))
			prompt.Parent = counter
			prompt.Triggered:Connect(function(player)
				StallService.Buy(player, plot, entry)
			end)
		end
		task.spawn(addVendor, entry, def)
		-- Brutzeln an Fritteuse/Grill/Ofen
		if SIZZLE[entry.data.id] then
			Audio.SetPlaying(Audio.Loop("loop_fryer", model:FindFirstChild("Counter") or model), true)
		end
	elseif entry.data.id == "ViewTower" then
		local door = model:FindFirstChild("ElevatorDoor")
		local panel = model:FindFirstChild("TopPanel")
		local topMarker = model:FindFirstChild("TowerTop")
		if door and panel and topMarker then
			local up = simplePrompt(door, "TowerUp", "tower_up", "⬆️", 10)
			up.Triggered:Connect(function(player)
				local character = player.Character
				if character then
					Audio.PlayAt("elevator_ding", door)
					character:PivotTo(topMarker.CFrame)
					Audio.PlayAt("elevator_ding", panel)
				end
			end)
			local down = simplePrompt(panel, "TowerDown", "tower_down", "⬇️", 8)
			down.Triggered:Connect(function(player)
				local character = player.Character
				if character then
					Audio.PlayAt("elevator_ding", panel)
					character:PivotTo(door.CFrame * CFrame.new(0, 1.5, -3.5) * CFrame.Angles(0, math.pi, 0))
					Audio.PlayAt("elevator_ding", door)
				end
			end)
		end
	elseif entry.data.id == "Toilet" then
		local door = model:FindFirstChild("Door")
		if door then
			local use = simplePrompt(door, "ToiletPrompt", "toilet_use", "🚻", 8)
			use.Triggered:Connect(function(player)
				local character = player.Character
				if not character or character:GetAttribute("InToilet") then
					return
				end
				local price = (plot.ownerUserId == player.UserId) and 0 or Catalog.PriceOf(entry.data)
				if price > 0 then
					if not Services.EconomyService.TrySpend(player, price) then
						Services.EconomyService.Notify(player, "msg_not_enough_coins")
						return
					end
					Services.EconomyService.CreditOwner(plot, price, true)
					Services.EconomyService.Notify(player, "msg_toilet_paid", price)
				end
				task.spawn(function()
					Services.GuestService.UseToilet(character, model, Config.TOILET_SECONDS)
					Services.EconomyService.Notify(player, "msg_toilet")
				end)
			end)
		end
	end
end

function StallService.Init(services)
	Services = services
end

function StallService.Start()
	Remotes.Get("Eat").OnServerInvoke = function(player, slot)
		return StallService.Eat(player, slot)
	end
	local function setup(player)
		inventory[player] = {}
		player.CharacterAdded:Connect(function()
			clearInventory(player)
			sendInventory(player)
		end)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in ipairs(Players:GetPlayers()) do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		inventory[player] = nil
	end)
end

return StallService
