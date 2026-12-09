--[[
	Fahrgeschäfte auf dem Client:
	- Kamera-Umschalter während der Fahrt (Third Person / Ego-Perspektive)
	- "Einsteigen"-Knöpfe in der eigenen Sprache und mit Ticketpreis
	- Countdown auf den Baustellen-Schildern
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ContextActionService = game:GetService("ContextActionService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)

local State = require(script.Parent.State)

local RideController = {}

local player = Players.LocalPlayer
local Controllers
local firstPerson = false
local riding = false

local function applyCamera()
	if riding and firstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
	end
end

function RideController.Leave()
	task.spawn(function()
		Remotes.Get("LeaveRide"):InvokeServer()
	end)
end

function RideController.SlideGo()
	task.spawn(function()
		Remotes.Get("SlideGo"):InvokeServer()
	end)
end

function RideController.ToggleCamera()
	firstPerson = not firstPerson
	applyCamera()
end

local function customName(prompt)
	local inst = prompt.Parent
	while inst and not inst:IsA("Model") do
		inst = inst.Parent
	end
	local name = inst and inst:GetAttribute("CustomName")
	if type(name) == "string" and name ~= "" then
		return name
	end
	return nil
end

local function localizePrompt(prompt)
	local textKey = prompt:GetAttribute("TextKey")
	if textKey then
		local price = prompt:GetAttribute("Price")
		if price ~= nil and (price <= 0 or prompt:GetAttribute("Owner") == player.UserId) then
			prompt.ActionText = State.T(textKey .. "_free")
		else
			prompt.ActionText = State.T(textKey, price)
		end
		local model = prompt.Parent and prompt.Parent.Parent
		local id = model and model:GetAttribute("ItemId")
		if id then
			prompt.ObjectText = (customName(prompt) or Catalog.Name(id, State.Lang()))
		end
		return
	end
	if prompt.Name == "StallPrompt" then
		local stallId = prompt:GetAttribute("ItemId")
		local stallDef = stallId and Catalog.Get(stallId)
		if stallDef then
			local price = prompt:GetAttribute("Price") or stallDef.price
			if prompt:GetAttribute("Owner") == player.UserId then
				prompt.ActionText = State.T("stall_prompt")
			else
				prompt.ActionText = State.T("stall_prompt_paid", price)
			end
			prompt.ObjectText = stallDef.icon .. " " .. (customName(prompt) or Catalog.Name(stallId, State.Lang()))
		end
		return
	end
	if prompt.Name ~= "RidePrompt" and prompt.Name ~= "SlidePartyPrompt" then
		return
	end
	local itemId = prompt:GetAttribute("ItemId")
	local def = itemId and Catalog.Get(itemId)
	if not def then
		return
	end
	local ticket = prompt:GetAttribute("Ticket") or def.ticket
	local owner = prompt:GetAttribute("Owner")
	local free = owner == player.UserId or ticket <= 0
	if prompt.Name == "SlidePartyPrompt" then
		prompt.ActionText = free and State.T("slide_party_prompt") or State.T("slide_party_prompt_paid", ticket)
	elseif def.lanes then
		prompt.ActionText = free and State.T("slide_solo_prompt") or State.T("slide_solo_prompt_paid", ticket)
	elseif free then
		prompt.ActionText = State.T("ride_prompt")
	else
		prompt.ActionText = State.T("ride_prompt_paid", ticket)
	end
	prompt.ObjectText = def.icon .. " " .. (customName(prompt) or Catalog.Name(itemId, State.Lang()))
end

local function updateSigns()
	local now = workspace:GetServerTimeNow()
	for _, sign in ipairs(CollectionService:GetTagged("ConstructionSign")) do
		local finishAt = sign:GetAttribute("FinishAt")
		local frame = sign:FindFirstChildOfClass("Frame")
		local textLabel = frame and frame:FindFirstChild("Label")
		local model = sign.Parent and sign.Parent.Parent
		local itemId = model and model:GetAttribute("ItemId")
		local def = itemId and Catalog.Get(itemId)
		if finishAt and textLabel and def then
			textLabel.Text = "🚧 " .. def.icon .. " " .. Localization.Duration(finishAt - now)
		end
	end
end

function RideController.Init(controllers)
	Controllers = controllers

	Remotes.Get("RideState").OnClientEvent:Connect(function(isRiding, _, extra, exitCFrame)
		riding = isRiding
		if not isRiding then
			firstPerson = false
			ContextActionService:UnbindAction("LeaveRide")
			-- sauber aufstehen und vor dem Fahrgeschäft landen
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.Sit = false
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
			local target = exitCFrame or extra
			if character and typeof(target) == "CFrame" then
				task.defer(function()
					character:PivotTo(target)
				end)
			end
		else
			-- E (Tastatur) / B (Controller) = aussteigen
			ContextActionService:BindActionAtPriority("LeaveRide", function(_, state)
				if state == Enum.UserInputState.Begin then
					RideController.Leave()
				end
				return Enum.ContextActionResult.Sink
			end, false, 3000, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
		end
		applyCamera()
		Controllers.UI.SetRiding(isRiding, extra == "party")
		if isRiding and Controllers.BuildController.IsBuilding() then
			Controllers.BuildController.Exit()
		end
	end)

	ProximityPromptService.PromptShown:Connect(function(prompt)
		localizePrompt(prompt)
	end)

	task.spawn(function()
		while true do
			updateSigns()
			task.wait(0.5)
		end
	end)
end

return RideController
