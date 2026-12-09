--[[
	NPC-Gäste: kommen durch den Eingang, laufen über Wege zu Fahrgeschäften und Ständen,
	bezahlen (Park-Coins an den Besitzer), fahren mit und gehen irgendwann wieder.
	Zufriedene Gäste bringen beim Gehen +1 Ruf.
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local GridUtil = require(Shared.GridUtil)
local Audio = require(Shared.Audio)

local GuestService = {}

local Services
local template = nil
local templateIsR15 = false

local SKIN = {
	Color3.fromRGB(255, 220, 185), Color3.fromRGB(234, 184, 146), Color3.fromRGB(198, 134, 94),
	Color3.fromRGB(141, 85, 54), Color3.fromRGB(255, 205, 160),
}
local CLOTHES = {
	Color3.fromRGB(239, 71, 76), Color3.fromRGB(66, 150, 245), Color3.fromRGB(255, 214, 72),
	Color3.fromRGB(150, 220, 90), Color3.fromRGB(160, 100, 230), Color3.fromRGB(255, 130, 190),
	Color3.fromRGB(56, 200, 190), Color3.fromRGB(255, 150, 60), Color3.fromRGB(250, 250, 250),
}
local PANTS = {
	Color3.fromRGB(50, 70, 140), Color3.fromRGB(40, 40, 50), Color3.fromRGB(120, 90, 60),
	Color3.fromRGB(90, 90, 100), Color3.fromRGB(60, 110, 70),
}

local ANIM_WALK = "rbxassetid://507777826"
local ANIM_IDLE = "rbxassetid://507766388"
local ANIM_SIT = "rbxassetid://2506281703"

local function pick(list)
	return list[math.random(1, #list)]
end

---------------------------------------------------------------------------
-- NPC-Modell
---------------------------------------------------------------------------
local function buildFallbackTemplate()
	-- Einfache Figur, falls kein R15-Avatar erzeugt werden kann
	local model = Instance.new("Model")
	model.Name = "Guest"
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 0
	root.Parent = model
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(1.6, 1.6, 1.6)
	head.CFrame = root.CFrame * CFrame.new(0, 1.8, 0)
	head.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = head
	weld.Parent = root
	local humanoid = Instance.new("Humanoid")
	humanoid.HipHeight = 2
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

local function getTemplate()
	if template then
		return template
	end
	local ok, model = pcall(function()
		local description = Instance.new("HumanoidDescription")
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if ok and model then
		template = model
		templateIsR15 = true
	else
		warn("[GuestService] R15-Gast konnte nicht erzeugt werden, nutze einfache Figur:", model)
		template = buildFallbackTemplate()
		templateIsR15 = false
	end
	template.Name = "Guest"
	return template
end

local function createGuestModel()
	local model = getTemplate():Clone()
	local skin, shirt, pants = pick(SKIN), pick(CLOTHES), pick(PANTS)
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BodyColors") or child:IsA("Shirt") or child:IsA("Pants") then
			child:Destroy()
		end
	end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Guests"
			local n = p.Name
			if n == "Head" or string.find(n, "Hand") then
				p.Color = skin
			elseif string.find(n, "Torso") or string.find(n, "Arm") or n == "HumanoidRootPart" then
				p.Color = shirt
			elseif string.find(n, "Leg") or string.find(n, "Foot") then
				p.Color = pants
			end
			if n == "HumanoidRootPart" and templateIsR15 then
				p.Transparency = 1
			end
		end
	end
	-- Kappe
	local head = model:FindFirstChild("Head")
	if head and math.random() < 0.5 then
		local cap = Instance.new("Part")
		cap.Name = "Cap"
		cap.Size = Vector3.new(1.3, 0.4, 1.4)
		cap.Color = pick(CLOTHES)
		cap.Material = Enum.Material.SmoothPlastic
		cap.CanCollide = false
		cap.Massless = true
		cap.CollisionGroup = "Guests"
		cap.CFrame = head.CFrame * CFrame.new(0, 0.6, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = cap
		weld.Parent = cap
		cap.Parent = model
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.WalkSpeed = Config.GUEST_WALKSPEED + math.random() * 3
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.BreakJointsOnDeath = false
	return model, humanoid
end

local function setupAnimations(humanoid)
	if not templateIsR15 then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local tracks = {}
	local ok = pcall(function()
		for name, id in pairs({ walk = ANIM_WALK, idle = ANIM_IDLE, sit = ANIM_SIT }) do
			local anim = Instance.new("Animation")
			anim.AnimationId = id
			tracks[name] = animator:LoadAnimation(anim)
		end
	end)
	if not ok then
		return nil
	end
	tracks.idle.Looped = true
	tracks.walk.Looped = true
	tracks.idle:Play()
	humanoid.Running:Connect(function(speed)
		if speed > 0.5 then
			if not tracks.walk.IsPlaying then
				tracks.walk:Play(0.2)
			end
		elseif tracks.walk.IsPlaying then
			tracks.walk:Stop(0.2)
		end
	end)
	humanoid.Seated:Connect(function(active)
		if active then
			tracks.walk:Stop(0.1)
			tracks.sit:Play(0.1)
		else
			tracks.sit:Stop(0.1)
		end
	end)
	return tracks
end

-- Verkäufer für Stände: steht still hinter der Theke, weiße Schürze und bunte Mütze
function GuestService.CreateVendor()
	local model, humanoid = createGuestModel()
	model.Name = "Vendor"
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Default"
			p.CanCollide = false
			if string.find(p.Name, "Torso") then
				p.Color = Color3.fromRGB(250, 250, 250)
			end
		end
	end
	if model.PrimaryPart then
		model.PrimaryPart.Anchored = true
	end
	humanoid.WalkSpeed = 0
	return model
end

-- Hausmeister: orange Weste, grüne Mütze, Besen in der Hand. Läuft (JanitorService steuert ihn).
function GuestService.CreateJanitor()
	local model, humanoid = createGuestModel()
	model.Name = "Janitor"
	local vest = Color3.fromRGB(255, 140, 40)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			local n = p.Name
			if string.find(n, "Torso") then
				p.Color = vest
			elseif string.find(n, "Leg") or string.find(n, "Foot") then
				p.Color = Color3.fromRGB(60, 90, 160)
			end
		end
	end
	local oldCap = model:FindFirstChild("Cap")
	if oldCap then
		oldCap:Destroy()
	end
	local function attach(to, props, offset)
		local part = Instance.new("Part")
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanQuery = false
		part.Massless = true
		part.CollisionGroup = "Guests"
		for k, v in pairs(props) do
			part[k] = v
		end
		part.CFrame = to.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = to
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
		return part
	end
	local head = model:FindFirstChild("Head")
	if head then
		attach(head, { Name = "Cap", Size = Vector3.new(1.3, 0.4, 1.4), Color = Color3.fromRGB(76, 175, 80) }, CFrame.new(0, 0.6, 0))
		attach(head, { Name = "CapBrim", Size = Vector3.new(1.2, 0.12, 0.6), Color = Color3.fromRGB(76, 175, 80) }, CFrame.new(0, 0.45, -0.85))
	end
	local hand = model:FindFirstChild("LeftHand") or model:FindFirstChild("Left Arm")
	if hand then
		-- Besen: Stiel + Borsten
		attach(hand, { Name = "BroomStick", Size = Vector3.new(0.15, 4.2, 0.15), Color = Color3.fromRGB(181, 128, 80) }, CFrame.new(0, -0.6, -0.3) * CFrame.Angles(math.rad(-20), 0, 0))
		attach(hand, { Name = "BroomHead", Size = Vector3.new(1.2, 0.5, 0.4), Color = Color3.fromRGB(255, 214, 72) }, CFrame.new(0, -2.6, -1.0) * CFrame.Angles(math.rad(-20), 0, 0))
	end
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	if torso then
		-- Reflektorstreifen
		attach(torso, { Name = "Stripe", Size = Vector3.new(torso.Size.X + 0.05, 0.25, torso.Size.Z + 0.05), Color = Color3.fromRGB(250, 250, 250), Material = Enum.Material.Neon }, CFrame.new(0, -0.2, 0))
	end
	humanoid.WalkSpeed = Config.JANITOR_WALKSPEED
	setupAnimations(humanoid)
	return model, humanoid
end

function GuestService.AnimateIdle(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local tracks = nil
		pcall(function()
			tracks = setupAnimations(humanoid)
		end)
		return tracks
	end
	return nil
end

local giveBalloon -- weiter unten definiert

local function bubble(model, text)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(2.2, 0, 2.2, 0)
	bb.StudsOffset = Vector3.new(0, 2.4, 0)
	bb.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.TextScaled = true
	label.Text = text
	label.Parent = bb
	bb.Parent = head
	task.delay(2.2, function()
		bb:Destroy()
	end)
end
GuestService.Bubble = bubble

---------------------------------------------------------------------------
-- Verhalten
---------------------------------------------------------------------------
local function cellPosition(plot, key)
	local x, z = GridUtil.KeyToCell(key)
	local jitter = Vector3.new((math.random() - 0.5) * 1.6, 0, (math.random() - 0.5) * 1.6)
	return GridUtil.CellWorld(plot.cframe, x, z) + jitter + Vector3.new(0, 1, 0)
end

local function moveTo(guest, position, timeout)
	local humanoid = guest.humanoid
	local root = guest.model.PrimaryPart
	if not root then
		return false
	end
	humanoid:MoveTo(position)
	local start = os.clock()
	while os.clock() - start < timeout do
		if not guest.alive then
			return false
		end
		local flat = Vector3.new(root.Position.X - position.X, 0, root.Position.Z - position.Z)
		if flat.Magnitude < 1.6 then
			return true
		end
		task.wait(0.15)
	end
	-- Hängt fest: ein Stück teleportieren
	guest.model:PivotTo(CFrame.new(position + Vector3.new(0, 2, 0)))
	return true
end

local function walkPath(plot, guest, path, decay)
	for i = 2, #path do
		if not guest.alive then
			return false
		end
		moveTo(guest, cellPosition(plot, path[i]), 4)
		guest.cell = path[i]
		guest.happiness = guest.happiness - decay
		guest.hunger = guest.hunger + 1.5
		guest.thirst = guest.thirst + 1.8
		guest.toilet = guest.toilet + 1.2
		if guest.toilet > 80 then
			guest.happiness = guest.happiness - 0.6
			if math.random() < 0.05 then
				bubble(guest.model, "🚽")
			end
		end
		if guest.noBins then
			guest.happiness = guest.happiness - 0.12
		end
		-- Müll in der Hand: Eimer in der Nähe benutzen, sonst irgendwann fallen lassen
		if guest.trash then
			local cx, cz = GridUtil.KeyToCell(path[i])
			local bin = Services.LitterService.NearestBin(plot, cx, cz)
			if bin then
				guest.trash = false
				bubble(guest.model, "🗑️")
				Services.LitterService.OpenBin(bin.model)
			else
				guest.trashSteps = guest.trashSteps - 1
				if guest.trashSteps <= 0 then
					guest.trash = false
					local root = guest.model.PrimaryPart
					if root then
						Services.LitterService.Drop(plot, root.Position)
					end
				end
			end
		end
		-- Müll in der Nähe gefällt niemandem
		local root = guest.model.PrimaryPart
		if root then
			local dirt = Services.LitterService.CountNear(plot, root.Position, Config.LITTER_ANNOY_RADIUS)
			if dirt > 0 then
				guest.happiness = guest.happiness - math.min(2.5, dirt * 0.6)
				if math.random() < 0.08 then
					bubble(guest.model, "🤢")
				end
			end
		end
	end
	return true
end

local function countComfort(plot)
	local benches, bins, green = 0, 0, 0
	for _, entry in pairs(plot.items) do
		if entry.complete then
			local def = Catalog.Get(entry.data.id)
			if def.tags then
				if def.tags.bench then
					benches = benches + 1
				end
				if def.tags.bin then
					bins = bins + 1
				end
				if def.tags.green then
					green = green + 1
				end
			end
		end
	end
	return benches, bins, green
end

local function chooseAttraction(plot, guest)
	local total = 0
	local options = {}
	for uid, att in pairs(plot.attractions) do
		if #att.access > 0 and not guest.unreachable[uid] and not att.def.noGuests then
			local weight
			local need = att.def.need
			if att.def.category == "ride" then
				weight = 3
			elseif need == "toilet" then
				weight = (guest.toilet > 50) and 8 or 0.1
			elseif need == "drink" then
				weight = (guest.thirst > 35) and 5 or 0.6
			elseif need == "view" then
				weight = 1.5
			elseif need == "fun" then
				weight = guest.balloon and 0.1 or 1.2
			else
				weight = (guest.hunger > 35) and 5 or 0.7
			end
			if guest.lastUid == uid then
				weight = weight * 0.15
			end
			total = total + weight
			table.insert(options, { att = att, weight = weight })
		end
	end
	if total <= 0 then
		return nil
	end
	local roll = math.random() * total
	for _, option in ipairs(options) do
		roll = roll - option.weight
		if roll <= 0 then
			return option.att
		end
	end
	return options[#options].att
end

-- Figur kurz unsichtbar machen (Toilette): alle Teile, Gesichter und Namensschilder
function GuestService.SetHidden(model, hidden)
	if not model then
		return
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			if hidden then
				if d:GetAttribute("OrigTransparency") == nil then
					d:SetAttribute("OrigTransparency", d.Transparency)
				end
				d.Transparency = 1
			else
				local orig = d:GetAttribute("OrigTransparency")
				if orig ~= nil then
					d.Transparency = orig
					d:SetAttribute("OrigTransparency", nil)
				end
			end
		elseif d:IsA("BillboardGui") then
			d.Enabled = not hidden
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root then
		root.Anchored = hidden
	end
end

-- In die Toilette gehen: an die Tür, verschwinden, nach ein paar Sekunden wieder heraus
function GuestService.UseToilet(character, toiletModel, seconds)
	local door = toiletModel and toiletModel:FindFirstChild("Door")
	if not character or not door then
		return
	end
	if character:GetAttribute("InToilet") then
		return
	end
	character:SetAttribute("InToilet", true)
	local outside = door.CFrame * CFrame.new(0, 1.3, 2.5) * CFrame.Angles(0, math.pi, 0)
	Audio.PlayAt("door_open", door)
	character:PivotTo(door.CFrame * CFrame.new(0, 0.6, -1.5))
	GuestService.SetHidden(character, true)
	door.Color = Color3.fromRGB(240, 80, 80) -- Tür "besetzt"
	task.delay(0.4, function()
		if door.Parent then
			Audio.PlayAt("door_close", door)
		end
	end)
	local waitTime = seconds or Config.TOILET_SECONDS
	task.delay(math.max(0.8, waitTime - 2.2), function()
		if door.Parent then
			Audio.PlayAt("toilet_flush", door)
		end
	end)
	task.wait(waitTime)
	if character.Parent then
		if door.Parent then
			Audio.PlayAt("door_open", door)
		end
		character:PivotTo(outside)
		GuestService.SetHidden(character, false)
		character:SetAttribute("InToilet", nil)
	end
	if door.Parent then
		door.Color = Color3.fromRGB(181, 128, 80)
	end
end

-- Preisreaktion: wie viel teurer als Standard? true = Gast zahlt, false = zu teuer
local function priceCheck(guest, price, base)
	local ratio
	if base > 0 then
		ratio = price / base
	else
		ratio = 1 + price / 3
	end
	if ratio > Config.PRICE_TOO_HIGH and math.random() < math.min(0.9, (ratio - Config.PRICE_TOO_HIGH) * 0.7) then
		guest.happiness = guest.happiness - 8
		bubble(guest.model, "💸")
		return false
	end
	-- Günstig = etwas glücklicher, teuer = etwas unglücklicher
	guest.happiness = guest.happiness + math.clamp((1 - ratio) * 6, -6, 4)
	return true
end

local function pay(plot, amount)
	if plot.isCopy then
		return -- Besuchskopien: NPC-Einnahmen zählen nicht (Besitzer erhält Offline-Einkommen)
	end
	Services.EconomyService.CreditOwner(plot, amount, false)
end

local function visitRide(plot, guest, att)
	local ride = att.entry.ride
	if not ride then
		return false
	end
	local price = Catalog.PriceOf(att.entry.data)
	if not priceCheck(guest, price, Catalog.BasePrice(att.def)) then
		return false
	end
	local waited = 0
	while waited < 25 and guest.alive do
		local ok = Services.RideService.TryBoard(ride, guest.humanoid, nil)
		if ok then
			pay(plot, price)
			bubble(guest.model, "🎟️")
			local rideTime = 0
			while guest.alive and Services.RideService.IsRiding(ride, guest.humanoid) and rideTime < 150 do
				task.wait(0.5)
				rideTime = rideTime + 0.5
			end
			if not guest.alive then
				return true
			end
			guest.humanoid.Sit = false
			task.wait(0.2)
			guest.model:PivotTo(CFrame.new(cellPosition(plot, guest.cell) + Vector3.new(0, 2, 0)))
			guest.happiness = guest.happiness + 12
			bubble(guest.model, (guest.happiness > Config.HAPPY_THRESHOLD) and "😄" or "🙂")
			return true
		end
		task.wait(1)
		waited = waited + 1
	end
	guest.happiness = guest.happiness - 5
	return false
end

-- Luftballon an einer Schnur über der Hand des Gastes
local BALLOON_COLORS = {
	Color3.fromRGB(239, 71, 76), Color3.fromRGB(255, 214, 72), Color3.fromRGB(66, 150, 245),
	Color3.fromRGB(150, 220, 90), Color3.fromRGB(255, 130, 190), Color3.fromRGB(160, 100, 230),
}
giveBalloon = function(guest)
	if guest.balloon then
		return
	end
	local model = guest.model
	local hand = model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm") or model.PrimaryPart
	if not hand then
		return
	end
	local balloon = Instance.new("Part")
	balloon.Name = "Balloon"
	balloon.Shape = Enum.PartType.Ball
	balloon.Size = Vector3.new(1.6, 1.6, 1.6)
	balloon.Material = Enum.Material.SmoothPlastic
	balloon.Color = BALLOON_COLORS[math.random(1, #BALLOON_COLORS)]
	balloon.CanCollide = false
	balloon.CanQuery = false
	balloon.CanTouch = false
	balloon.Massless = true
	balloon.CFrame = hand.CFrame * CFrame.new(0, 5, 0)
	local w = Instance.new("Weld")
	w.Part0 = hand
	w.Part1 = balloon
	w.C0 = CFrame.new(0.3, 5, 0)
	w.Parent = balloon
	local a0 = Instance.new("Attachment")
	a0.Parent = hand
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.8, 0)
	a1.Parent = balloon
	local rope = Instance.new("RopeConstraint")
	rope.Attachment0 = a0
	rope.Attachment1 = a1
	rope.Length = 4.2
	rope.Visible = true
	rope.Thickness = 0.05
	rope.Color = BrickColor.new("White")
	rope.Parent = balloon
	balloon.Parent = model
	guest.balloon = balloon
end

-- Maskottchen in der Nähe: Gäste freuen sich (mit kurzer Sperre pro Gast)
function GuestService.Cheer(plot, position, radius, amount)
	local now = os.clock()
	local count = 0
	for guest in pairs(plot.guests or {}) do
		local root = guest.alive and guest.model.PrimaryPart
		if root and (root.Position - position).Magnitude <= radius and now - (guest.lastCheer or 0) > 20 then
			guest.lastCheer = now
			guest.happiness = guest.happiness + amount
			bubble(guest.model, (math.random() < 0.5) and "😍" or "👋")
			count = count + 1
		end
	end
	return count
end

local function visitStall(plot, guest, att)
	local need = att.def.need
	local price = Catalog.PriceOf(att.entry.data)
	if not priceCheck(guest, price, Catalog.BasePrice(att.def)) then
		return false
	end
	if need == "toilet" and att.entry.model then
		GuestService.UseToilet(guest.model, att.entry.model, Config.TOILET_SECONDS)
	elseif att.def.seating and att.entry.model then
		-- Restaurant: hineingehen, an einen freien Tisch setzen, essen
		local chair
		for _, d in ipairs(att.entry.model:GetDescendants()) do
			if d:IsA("Seat") and d:GetAttribute("DineSeat") and d.Occupant == nil and not d:GetAttribute("Reserved") then
				chair = d
				break
			end
		end
		if chair then
			chair:SetAttribute("Reserved", true)
			guest.model:PivotTo(chair.CFrame * CFrame.new(0, 2.5, 0))
			task.wait(0.1)
			chair:Sit(guest.humanoid)
			task.wait(1)
			bubble(guest.model, "🍝")
			task.wait(5 + math.random() * 4)
			bubble(guest.model, "😋")
			guest.humanoid.Sit = false
			local weld = chair:FindFirstChild("SeatWeld")
			if weld then
				weld:Destroy()
			end
			chair:SetAttribute("Reserved", nil)
			task.wait(0.2)
			guest.model:PivotTo(CFrame.new(cellPosition(plot, guest.cell) + Vector3.new(0, 2, 0)))
			guest.happiness = guest.happiness + 6 -- gemütlich sitzen
		else
			task.wait(2 + math.random())
		end
	else
		task.wait((need == "view") and (3 + math.random() * 2) or (1.5 + math.random()))
	end
	if not guest.alive or not plot.attractions[att.uid] then
		return false
	end
	if price > 0 then
		pay(plot, price)
		if need == "food" or need == "drink" then
			Audio.PlayAt("cash_register", att.entry.model:FindFirstChild("Counter") or att.entry.model, 0.5)
		end
	end
	bubble(guest.model, att.def.icon)
	if need == "toilet" then
		guest.toilet = 0
		guest.happiness = guest.happiness + 6
	elseif need == "drink" then
		guest.thirst = 0
		guest.happiness = guest.happiness + 6
		guest.trash = true
		guest.trashSteps = math.random(3, 8)
	elseif need == "view" then
		guest.happiness = guest.happiness + 10
	elseif need == "fun" then
		guest.happiness = guest.happiness + 7
		giveBalloon(guest)
	else
		guest.hunger = 0
		guest.happiness = guest.happiness + 8
		guest.trash = true
		guest.trashSteps = math.random(3, 8)
	end
	if att.def.seating then
		guest.trash = false -- im Restaurant wird abgeräumt
	end
	task.wait(1)
	return true
end

local function runGuest(plot, guest)
	local benches, bins, green = countComfort(plot)
	local decay = 0.35 * (1 - math.min(0.6, benches * 0.06)) * (1 - math.min(0.3, bins * 0.05))
	guest.happiness = 50 + math.min(15, green * 0.5) + plot.rating * 0.15
	-- Wohlfühl im Park (Deko, Sauberkeit) wirkt direkt auf die Laune: 100 = +12, 50 = 0, 0 = −12
	local wellbeing = plot.model:GetAttribute("Wellbeing") or 60
	guest.happiness = guest.happiness + (wellbeing - 50) * 0.24
	guest.noBins = bins == 0
	local entryKeys = Services.PlotService.EntryKeys(plot)
	guest.cell = pick(entryKeys)
	moveTo(guest, cellPosition(plot, guest.cell), 6)

	local activities = math.random(3, 6)
	while activities > 0 and guest.alive do
		local att = chooseAttraction(plot, guest)
		if not att then
			break
		end
		local path = Services.PlotService.FindPath(plot, guest.cell, att.access)
		if not path then
			guest.unreachable[att.uid] = true
		else
			walkPath(plot, guest, path, decay)
			if guest.alive and plot.attractions[att.uid] then
				if att.def.category == "ride" then
					visitRide(plot, guest, att)
				else
					visitStall(plot, guest, att)
				end
				guest.lastUid = att.uid
			end
			activities = activities - 1
			if guest.hunger > 60 then
				guest.happiness = guest.happiness - 4
			end
			if guest.thirst > 70 then
				guest.happiness = guest.happiness - 3
			end
			task.wait(0.5 + math.random() * 1.5)
		end
	end

	-- Zurück zum Ausgang
	if guest.alive then
		local path = Services.PlotService.FindPath(plot, guest.cell, entryKeys)
		if path then
			walkPath(plot, guest, path, 0)
		end
		local exitPos = plot.spawnCFrame.Position
		moveTo(guest, exitPos, 6)
	end
	if guest.alive and plot.ownerPlayer and not plot.isCopy then
		local data = Services.DataService.Get(plot.ownerPlayer)
		if data then
			data.stats.guests = (data.stats.guests or 0) + 1
		end
		if guest.happiness >= Config.HAPPY_THRESHOLD then
			Services.EconomyService.AddReputation(plot.ownerPlayer, 1)
			Services.EconomyService.AddSmiley(plot.ownerPlayer, true)
			bubble(guest.model, "😊")
			Audio.PlayAt("guest_happy", guest.model)
		elseif guest.happiness < Config.UNHAPPY_THRESHOLD then
			Services.EconomyService.AddSmiley(plot.ownerPlayer, false)
			bubble(guest.model, "😞")
		end
	end
end

local function guestCount(plot)
	local n = 0
	for _ in pairs(plot.guests or {}) do
		n = n + 1
	end
	return n
end

local function updateGuestCount(plot)
	plot.model:SetAttribute("GuestCount", guestCount(plot))
	if plot.ownerPlayer then
		Services.EconomyService.MarkDirty(plot.ownerPlayer)
	end
end

local function spawnGuest(plot)
	local model, humanoid = createGuestModel()
	model:PivotTo(plot.spawnCFrame * CFrame.new((math.random() - 0.5) * 6, 0, 0))
	model.Parent = plot.guestsFolder
	if model.PrimaryPart then
		pcall(function()
			model.PrimaryPart:SetNetworkOwner(nil)
		end)
	end
	setupAnimations(humanoid)
	local guest = {
		model = model,
		humanoid = humanoid,
		alive = true,
		hunger = math.random(0, 40),
		thirst = math.random(0, 40),
		toilet = math.random(0, 30),
		happiness = 60,
		unreachable = {},
		token = plot.guestToken,
	}
	plot.guests[guest] = true
	updateGuestCount(plot)
	task.spawn(function()
		local ok, err = pcall(runGuest, plot, guest)
		if not ok then
			warn("[GuestService] Gast-Fehler:", err)
		end
		guest.alive = false
		if plot.guests then
			plot.guests[guest] = nil
		end
		model:Destroy()
		updateGuestCount(plot)
	end)
end

local function targetGuests(plot)
	local rides, stalls = 0, 0
	for _, att in pairs(plot.attractions) do
		if #att.access > 0 then
			if att.def.category == "ride" then
				rides = rides + 1
			else
				stalls = stalls + 1
			end
		end
	end
	if rides + stalls == 0 then
		return 0
	end
	local base = 2 + rides * 3 + stalls
	return math.min(Config.MAX_GUESTS_PER_PARK, math.floor(base * (0.6 + plot.rating / 250)))
end

function GuestService.StartPlot(plot)
	local token = {}
	plot.guestToken = token
	plot.guests = {}
	task.spawn(function()
		while plot.guestToken == token do
			if guestCount(plot) < targetGuests(plot) then
				spawnGuest(plot)
			end
			task.wait(math.random(Config.GUEST_SPAWN_MIN, Config.GUEST_SPAWN_MAX))
		end
	end)
end

function GuestService.StopPlot(plot)
	plot.guestToken = nil
	if plot.guests then
		for guest in pairs(plot.guests) do
			guest.alive = false
		end
	end
	plot.guests = {}
	plot.guestsFolder:ClearAllChildren()
end

function GuestService.Init(services)
	Services = services
	pcall(function()
		PhysicsService:RegisterCollisionGroup("Guests")
	end)
	PhysicsService:CollisionGroupSetCollidable("Guests", "Guests", false)
	task.spawn(getTemplate)
end

function GuestService.Start() end

return GuestService
