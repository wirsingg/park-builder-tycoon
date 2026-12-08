--[[
	Bau-Modus auf dem Client:
	- Vorschau ("Geist") folgt Maus bzw. Fingertipp, rastet aufs Raster ein, grün = frei / rot = blockiert
	- PC: Klick platziert (Wege: gedrückt halten und ziehen), R dreht, Q beendet
	- Touch: Tippen setzt die Vorschau, ✔ platziert; 1x1-Teile werden direkt beim Tippen gesetzt
	- Abriss-Modus und Anklicken eigener Bauteile (öffnet das Verwalten-Fenster)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local GridUtil = require(Shared.GridUtil)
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

local function isTouch()
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

local function myPlot()
	return State.MyPlot()
end

-- Belegung aus den Attributen der Modelle im eigenen Grundstück
local function occupancy(plot)
	local occupied = {}
	for _, model in ipairs(plot.Items:GetChildren()) do
		local x, z = model:GetAttribute("X"), model:GetAttribute("Z")
		local w, d = model:GetAttribute("W"), model:GetAttribute("D")
		local uid = model:GetAttribute("Uid")
		if x and w then
			for ix = x, x + w - 1 do
				for iz = z, z + d - 1 do
					occupied[GridUtil.Key(ix, iz)] = uid
				end
			end
		end
	end
	return occupied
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
	-- Grundfläche sichtbar machen
	local base = model.PrimaryPart
	base.Transparency = 0.5
	highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.55
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = model
	model.Parent = workspace.CurrentCamera
	ghost = model
end

local function updateGhost()
	local plot = myPlot()
	if not plot or not ghost then
		return
	end
	local floor = plot:FindFirstChild("Floor")
	local result = screenRay(currentScreenPos(), { floor })
	if not result then
		ghost.Parent = nil
		anchorX = nil
		return
	end
	ghost.Parent = workspace.CurrentCamera
	local w, d = GridUtil.Footprint(currentItem, rotation)
	local x, z = GridUtil.WorldToAnchor(floor.CFrame * CFrame.new(0, 0.5, 0), result.Position, w, d)
	x = math.clamp(x, 0, 40 - w)
	z = math.clamp(z, 0, 40 - d)
	anchorX, anchorZ = x, z
	local plotCF = floor.CFrame * CFrame.new(0, 0.5, 0)
	ghost:PivotTo(GridUtil.ItemCFrame(plotCF, currentItem, x, z, rotation))
	local def = Catalog.Get(currentItem)
	local cost = Controllers.UI.ItemCost(currentItem, def)
	valid = GridUtil.IsFree(occupancy(plot), x, z, w, d)
		and State.data.coins >= cost
		and State.data.reputation >= def.rep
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
-- Eigene Bauteile finden (Abriss / Verwalten)
---------------------------------------------------------------------------
local function itemAt(screenPos)
	local plot = myPlot()
	if not plot then
		return nil
	end
	local result = screenRay(screenPos, { plot.Items })
	if not result then
		return nil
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
-- Öffentliche Funktionen
---------------------------------------------------------------------------
function BuildController.Enter(itemId)
	BuildController.Exit()
	if not myPlot() then
		Controllers.UI.Toast(State.T("msg_no_plot"), Controllers.UI.Colors.red)
		return
	end
	mode = "place"
	currentItem = itemId
	pointerPos = nil
	makeGhost(itemId)
	Controllers.UI.ShowBuildHud(itemId, false)
end

function BuildController.EnterDemolish()
	BuildController.Exit()
	mode = "demolish"
	Controllers.UI.ShowBuildHud(nil, true)
end

function BuildController.Exit()
	mode = nil
	currentItem = nil
	dragging = false
	clearGhost()
	setHover(nil)
	Controllers.UI.HideBuildHud()
end

function BuildController.Rotate()
	if mode == "place" then
		rotation = (rotation + 1) % 4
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

	RunService.RenderStepped:Connect(function()
		if mode == "place" then
			updateGhost()
			if dragging and anchorX then
				local def = Catalog.Get(currentItem)
				if def.category == "path" and GridUtil.Key(anchorX, anchorZ) ~= lastPlacedKey then
					place()
				end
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
				dragging = true
				lastPlacedKey = nil
				place()
			elseif mode == "demolish" then
				demolish(itemAt(mousePos))
			else
				local model = itemAt(mousePos)
				if model then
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
			dragging = false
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
			local def = Catalog.Get(currentItem)
			if def.size[1] == 1 and def.size[2] == 1 then
				place()
			end
		elseif mode == "demolish" then
			demolish(itemAt(screen))
		else
			local model = itemAt(screen)
			if model then
				Controllers.UI.OpenManage(model)
			end
		end
	end)
end

return BuildController
