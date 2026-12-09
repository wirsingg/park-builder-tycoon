--[[
	Bauen, Abreißen, Ticketpreise und Baustellen-Timer.
	Alle Prüfungen laufen auf dem Server (Client zeigt nur eine Vorschau).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local GridUtil = require(Shared.GridUtil)
local Remotes = require(Shared.Remotes)
local Audio = require(Shared.Audio)

local BuildService = {}

local Services

local function findItemIndex(data, uid)
	for i, item in ipairs(data.items) do
		if item.uid == uid then
			return i
		end
	end
	return nil
end

local function ownPlot(player)
	local plot = Services.PlotService.GetPlotOfPlayer(player)
	if not plot or plot.isCopy then
		return nil
	end
	return plot
end

function BuildService.Place(player, itemId, x, z, rot)
	if type(itemId) ~= "string" or type(x) ~= "number" or type(z) ~= "number" or type(rot) ~= "number" then
		return false, "msg_blocked"
	end
	x, z, rot = math.floor(x), math.floor(z), math.floor(rot) % 4
	local def = Catalog.Get(itemId)
	if not def or def.category == "system" or def.category == "mascot" or def.category == "reward" then
		return false, "msg_blocked"
	end
	local data = Services.DataService.Get(player)
	local plot = ownPlot(player)
	if not data or not plot then
		return false, "msg_not_owner"
	end
	if data.reputation < def.rep and not data.unlocked[itemId] then
		return false, "msg_needs_rep"
	end
	local cost = def.cost
	if def.special then
		if not data.specials[itemId] then
			return false, "msg_need_special"
		end
		if (data.specialPlacements[itemId] or 0) == 0 then
			cost = 0 -- erste Platzierung ist im Robux-Kauf enthalten
		end
	end
	local w, d = GridUtil.Footprint(itemId, rot)
	-- Brücken dürfen über Wasser, Bänke/Mülleimer auf Wege gebaut werden
	local allow = function(uid)
		local other = plot.items[uid]
		return other ~= nil and Catalog.CanStackOn(itemId, other.data.id)
	end
	if not GridUtil.IsFree(plot.occupied, x, z, w, d, nil, allow, plot.shape) then
		return false, def.bridge and "msg_need_water" or "msg_blocked"
	end
	if not Services.EconomyService.TrySpend(player, cost) then
		return false, "msg_not_enough_coins"
	end
	if def.special then
		data.specialPlacements[itemId] = (data.specialPlacements[itemId] or 0) + 1
	end
	local item = {
		uid = Services.DataService.NewUid(data),
		id = itemId,
		x = x,
		z = z,
		r = rot,
		finishAt = os.time() + math.floor((def.buildTime or 0) * (Services.MonetizationService.HasPass(player, "FastBuild") and Config.FASTBUILD_FACTOR or 1)),
		paid = cost,
	}
	table.insert(data.items, item)
	local placed = Services.PlotService.RenderItem(plot, item)
	if placed and placed.model then
		Audio.PlayAt((def.category == "path" or def.water) and "place" or "build_hammer", placed.model, (def.category == "path") and 0.5 or 1)
	end
	Services.PlotService.Rebuild(plot)
	Services.EconomyService.MarkDirty(player)
	if def.category == "ride" or def.category == "stall" then
		Services.EconomyService.Notify(player, "msg_placed", Catalog.Name(itemId, data.lang))
	end
	return true
end

function BuildService.Remove(player, uid)
	local data = Services.DataService.Get(player)
	local plot = ownPlot(player)
	if not data or not plot or type(uid) ~= "number" then
		return false, "msg_not_owner"
	end
	local index = findItemIndex(data, uid)
	if not index then
		return false, "msg_cannot_remove"
	end
	local item = data.items[index]
	local def = Catalog.Get(item.id)
	local paid = item.paid
	if paid == nil then
		paid = def.cost
	end
	local refund = math.floor(paid * Config.SELL_REFUND)
	if def.special and (data.specialPlacements[item.id] or 0) > 0 then
		-- Specials: abgerissenes Exemplar darf erneut gratis platziert werden
		data.specialPlacements[item.id] = data.specialPlacements[item.id] - 1
		refund = 0
	end
	table.remove(data.items, index)
	local old = plot.items[uid]
	if old and old.model and old.model.PrimaryPart then
		Audio.PlayAt("demolish", old.model.PrimaryPart.Position, (def.category == "path") and 0.5 or 1)
	end
	Services.PlotService.RemoveItem(plot, uid)
	Services.PlotService.Rebuild(plot)
	if refund > 0 then
		Services.EconomyService.AddCoins(player, refund)
	end
	Services.EconomyService.Notify(player, "msg_sold", refund)
	return true
end

function BuildService.SetTicket(player, uid, price)
	local data = Services.DataService.Get(player)
	local plot = ownPlot(player)
	if not data or not plot or type(uid) ~= "number" or type(price) ~= "number" then
		return false
	end
	local entry = plot.items[uid]
	if not entry then
		return false
	end
	local def = Catalog.Get(entry.data.id)
	if not Catalog.HasPrice(def) then
		return false
	end
	price = math.clamp(math.floor(price), 0, Catalog.MaxPrice(def, Config.TICKET_MAX_FACTOR))
	entry.data.ticket = price
	entry.model:SetAttribute("Ticket", price)
	for _, d in ipairs(entry.model:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "StallPrompt" then
			d:SetAttribute("Price", price)
		end
	end
	Services.EconomyService.MarkDirty(player)
	if entry.ride then
		Services.RideService.RefreshPrompt(entry.ride)
	end
	return true, price
end

-- Text über den Roblox-Filter schicken. Gibt nil zurück, wenn er nicht erlaubt ist.
local function filterName(player, text)
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, player.UserId)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(result) ~= "string" then
		return nil
	end
	-- Wurde etwas ausgeblendet (###), lehnen wir den Namen ab
	if string.find(result, "#") and not string.find(text, "#") then
		return nil
	end
	return result
end

local MAX_NAME = 30

function BuildService.Rename(player, kind, uid, text)
	local data = Services.DataService.Get(player)
	local plot = ownPlot(player)
	if not data or not plot or type(text) ~= "string" then
		return false, "msg_not_owner"
	end
	text = string.gsub(text, "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	text = string.gsub(text, "[%c]", "")
	local length = utf8.len(text)
	if not length or length < 1 or length > MAX_NAME then
		return false, "msg_name_invalid"
	end
	local filtered = filterName(player, text)
	if not filtered then
		return false, "msg_name_invalid"
	end
	if kind == "park" then
		data.parkName = filtered
		Services.PlotService.RefreshParkName(plot)
	elseif kind == "item" and type(uid) == "number" then
		local entry = plot.items[uid]
		if not entry or not entry.complete then
			return false, "msg_cannot_remove"
		end
		local def = Catalog.Get(entry.data.id)
		if def.category ~= "ride" and def.category ~= "stall" then
			return false, "msg_cannot_remove"
		end
		entry.data.name = filtered
		Services.PlotService.ApplyItemName(plot, entry)
	else
		return false, "msg_name_invalid"
	end
	Services.EconomyService.Notify(player, "msg_renamed", filtered)
	return true, filtered
end

-- Restzeit einer Baustelle
local function remaining(item)
	return math.max(0, (item.finishAt or 0) - os.time())
end

function BuildService.RequestInstantFinish(player, uid)
	local data = Services.DataService.Get(player)
	local plot = ownPlot(player)
	if not data or not plot or type(uid) ~= "number" then
		return false
	end
	local entry = plot.items[uid]
	if not entry or entry.complete then
		return false
	end
	local tier = Config.GetInstantFinishTier(remaining(entry.data))
	if not Services.EconomyService.TrySpendSpecial(player, tier.special) then
		Services.EconomyService.Notify(player, "msg_need_special_coins")
		return false, "need_special"
	end
	return BuildService.FinishNow(player, uid)
end

-- Nach erfolgreichem Kauf: Baustelle sofort fertigstellen
function BuildService.FinishNow(player, uid)
	local plot = ownPlot(player)
	if not plot then
		return false
	end
	local entry = uid and plot.items[uid]
	if not entry or entry.complete then
		-- Fallback: Baustelle mit der längsten Restzeit
		entry = nil
		local best = 0
		for _, candidate in pairs(plot.items) do
			if not candidate.complete and remaining(candidate.data) > best then
				best = remaining(candidate.data)
				entry = candidate
			end
		end
	end
	if not entry then
		return false
	end
	entry.data.finishAt = os.time()
	BuildService.Complete(plot, entry)
	Services.PlotService.Rebuild(plot)
	return true
end

function BuildService.Complete(plot, entry)
	local data = entry.data
	local newEntry = Services.PlotService.RenderItem(plot, data)
	local def = Catalog.Get(data.id)
	if newEntry and newEntry.model and def.category ~= "path" and not def.water and (def.buildTime or 0) >= 4 then
		Audio.PlayAt("build_done", newEntry.model)
	end
	local owner = plot.ownerPlayer
	if owner and (def.category == "ride" or def.category == "stall") then
		local profile = Services.DataService.Get(owner)
		local lang = profile and profile.lang or "de"
		Services.EconomyService.Notify(owner, "msg_finished", Catalog.Name(data.id, lang))
		-- Hinweis, falls kein Weg angrenzt
		local w, d = GridUtil.Footprint(data.id, data.r)
		local connected = false
		for _, cell in ipairs(GridUtil.Neighbors(data.x, data.z, w, d)) do
			if plot.paths[GridUtil.Key(cell[1], cell[2])] then
				connected = true
				break
			end
		end
		if not connected then
			task.delay(2, function()
				if owner.Parent then
					Services.EconomyService.Notify(owner, "msg_need_path")
				end
			end)
		end
	end
	return newEntry
end

function BuildService.Init(services)
	Services = services
end

function BuildService.Start()
	Remotes.Get("Place").OnServerInvoke = function(player, itemId, x, z, rot)
		return BuildService.Place(player, itemId, x, z, rot)
	end
	Remotes.Get("Remove").OnServerInvoke = function(player, uid)
		return BuildService.Remove(player, uid)
	end
	Remotes.Get("SetTicket").OnServerInvoke = function(player, uid, price)
		return BuildService.SetTicket(player, uid, price)
	end
	Remotes.Get("Rename").OnServerInvoke = function(player, kind, uid, text)
		return BuildService.Rename(player, kind, uid, text)
	end
	Remotes.Get("InstantFinish").OnServerInvoke = function(player, uid)
		return BuildService.RequestInstantFinish(player, uid)
	end

	-- Baustellen-Timer (laufen auch, während der Besitzer offline ist, da sie auf os.time() basieren)
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.time()
			for _, plot in ipairs(Services.PlotService.Plots) do
				if plot.ownerUserId ~= 0 then
					local changed = false
					local finished = {}
					for _, entry in pairs(plot.items) do
						if not entry.complete and (entry.data.finishAt or 0) <= now then
							table.insert(finished, entry)
						end
					end
					for _, entry in ipairs(finished) do
						BuildService.Complete(plot, entry)
						changed = true
					end
					if changed then
						Services.PlotService.Rebuild(plot)
						if plot.ownerPlayer then
							Services.EconomyService.MarkDirty(plot.ownerPlayer)
						end
					end
				end
			end
		end
	end)
end

return BuildService
