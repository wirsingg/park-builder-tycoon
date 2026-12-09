--[[
	Essens- und Getränkestände für echte Spieler:
	"Kaufen"-Knopf an der Theke -> Spieler bekommt Essen als Werkzeug in die Hand und kann es essen.
	Besucher zahlen den Standpreis an den Parkbesitzer, der Besitzer isst im eigenen Park gratis.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Remotes = require(Shared.Remotes)

local StallService = {}

local Services
local MAX_FOOD = 2 -- eine Sache pro Hand
local BITES = 3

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
			list[slot] = { id = item.id, bites = item.bites, maxBites = BITES }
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
	item.bites = item.bites - 1
	bubble(player.Character, (item.bites > 0) and "😋" or "😄")
	if item.bites <= 0 then
		if item.model then
			item.model:Destroy()
		end
		inv[slot] = nil
		Services.EconomyService.Notify(player, "msg_yum")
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
	local price = (plot.ownerUserId == player.UserId) and 0 or def.price
	if price > 0 then
		if not Services.EconomyService.TrySpend(player, price) then
			Services.EconomyService.Notify(player, "msg_not_enough_coins")
			return
		end
		Services.EconomyService.CreditOwner(plot, price, true)
	end
	inv[freeSlot] = {
		id = entry.data.id,
		bites = BITES,
		model = attachFood(character, freeSlot, entry.data.id),
	}
	sendInventory(player)
	Services.EconomyService.Notify(player, "msg_bought_food")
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
			prompt:SetAttribute("Price", def.price)
			prompt.Parent = counter
			prompt.Triggered:Connect(function(player)
				StallService.Buy(player, plot, entry)
			end)
		end
		task.spawn(addVendor, entry, def)
	elseif entry.data.id == "ViewTower" then
		local door = model:FindFirstChild("ElevatorDoor")
		local panel = model:FindFirstChild("TopPanel")
		local topMarker = model:FindFirstChild("TowerTop")
		if door and panel and topMarker then
			local up = simplePrompt(door, "TowerUp", "tower_up", "⬆️", 10)
			up.Triggered:Connect(function(player)
				local character = player.Character
				if character then
					character:PivotTo(topMarker.CFrame)
				end
			end)
			local down = simplePrompt(panel, "TowerDown", "tower_down", "⬇️", 8)
			down.Triggered:Connect(function(player)
				local character = player.Character
				if character then
					character:PivotTo(door.CFrame * CFrame.new(0, 1.5, -3.5) * CFrame.Angles(0, math.pi, 0))
				end
			end)
		end
	elseif entry.data.id == "Toilet" then
		local door = model:FindFirstChild("Door")
		if door then
			local use = simplePrompt(door, "ToiletPrompt", "toilet_use", "🚻", 8)
			use.Triggered:Connect(function(player)
				Services.EconomyService.Notify(player, "msg_toilet")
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
