--[[
	Studio-Plugin "Park-Modelle einbacken" (wird von SPIEL-AKTUALISIEREN.bat installiert).

	Warum: Auf den Roblox-Servern darf InsertService:LoadAsset nur Modelle laden, die dem Besitzer
	des Spiels gehören und schon freigegeben sind, und es kann lange dauern. In Studio klappt es
	sofort. Deshalb sah das Spiel live anders aus als in Studio (Zaun, Berge ...).

	Lösung: Beim Öffnen der Spieldatei in Studio lädt dieses Plugin alle Modelle aus AssetIds
	und legt sie in ServerStorage/ParkModels ab. Damit stecken sie IN der Spieldatei, und beim
	Veröffentlichen kommen sie mit. Live muss nichts mehr nachgeladen werden.
]]

local RunService = game:GetService("RunService")
if not RunService:IsEdit() then
	return
end

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local FOLDER_NAME = "ParkModels"
local busy = false

local function readIds()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local module = shared and shared:FindFirstChild("AssetIds")
	if not (module and module:IsA("ModuleScript")) then
		return nil
	end
	-- Frische Kopie: require merkt sich Module, die Datei kann sich seit dem letzten Lauf geändert haben
	local copy = module:Clone()
	local ok, ids = pcall(require, copy)
	copy:Destroy()
	if ok and type(ids) == "table" and type(ids.Models) == "table" then
		return ids
	end
	return nil
end

local function bake(manual)
	if busy then
		return
	end
	local ids = readIds()
	if not ids then
		if manual then
			warn("[Park-Modelle] Keine Park-Builder-Spieldatei geöffnet (ReplicatedStorage/Shared/AssetIds fehlt).")
		end
		return
	end
	busy = true
	local folder = ServerStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ServerStorage
	end
	local todo = {}
	local wanted = {}
	for itemId, assetId in pairs(ids.Models) do
		if type(assetId) == "number" and assetId > 0 then
			wanted[itemId] = assetId
			local have = folder:FindFirstChild(itemId)
			if not (have and have:GetAttribute("AssetId") == assetId) then
				table.insert(todo, { itemId = itemId, assetId = assetId })
			end
		end
	end
	-- Modelle ohne ID in AssetIds aufräumen (geänderte IDs werden unten ersetzt)
	for _, child in ipairs(folder:GetChildren()) do
		if not wanted[child.Name] then
			child:Destroy()
		end
	end
	if #todo == 0 then
		print(("[Park-Modelle] Alle %d Modelle sind schon in der Spieldatei. Du kannst veröffentlichen."):format(#folder:GetChildren()))
		busy = false
		return
	end
	print(("[Park-Modelle] Lade %d Modelle in die Spieldatei ... bitte warten"):format(#todo))
	local recording = ChangeHistoryService:TryBeginRecording("Park-Modelle einbacken")
	local okCount, failed = 0, {}
	for i, t in ipairs(todo) do
		local result
		for attempt = 1, 3 do
			local ok, res = pcall(function()
				return InsertService:LoadAsset(t.assetId)
			end)
			if ok and res then
				result = res
				break
			end
			result = nil
			if attempt == 3 then
				table.insert(failed, ("%s (%d): %s"):format(t.itemId, t.assetId, tostring(res)))
			else
				task.wait(1)
			end
		end
		if result then
			local kids = result:GetChildren()
			local inner = result
			if #kids == 1 and kids[1]:IsA("Model") then
				inner = kids[1]
			end
			inner.Name = t.itemId
			inner:SetAttribute("AssetId", t.assetId)
			local old = folder:FindFirstChild(t.itemId)
			if old then
				old:Destroy()
			end
			inner.Parent = folder
			if inner ~= result then
				result:Destroy()
			end
			okCount = okCount + 1
			print(("[Park-Modelle] %d/%d  %s  ok"):format(i, #todo, t.itemId))
		end
	end
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	if #failed == 0 then
		print(("[Park-Modelle] FERTIG: %d Modelle eingebacken. Jetzt Datei > Veröffentlichen in Roblox."):format(okCount))
	else
		warn(("[Park-Modelle] %d Modelle eingebacken, %d fehlgeschlagen:"):format(okCount, #failed))
		for _, line in ipairs(failed) do
			warn("   " .. line)
		end
		warn("[Park-Modelle] Bitte einen Screenshot dieser Ausgabe an Claude schicken.")
	end
	busy = false
end

local toolbar = plugin:CreateToolbar("Park Builder Tycoon")
local button = toolbar:CreateButton("Modelle einbacken", "Alle 3D-Modelle in die Spieldatei laden (für das Live-Spiel)", "")
button.ClickableWhenViewportHidden = true
button.Click:Connect(function()
	task.spawn(bake, true)
	button:SetActive(false)
end)

-- Automatisch kurz nach dem Öffnen der Spieldatei
task.delay(4, function()
	bake(false)
end)
