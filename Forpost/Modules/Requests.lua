-- The Requests tab: on one character you ask for something that another carries. When that one opens a mailbox, one button
-- puts exactly that on a letter. What each carries is written down when it leaves a mailbox or the game.
local ADDON, ns = ...

local UI, Items, Layout, Draft, Panel = ns.UI, ns.Items, ns.Layout, ns.Draft, ns.Panel

local Requests = { key = "requests", name = "Requests", order = 45 }
ns.Requests = Requests

ns.defaults.requests = true
ns.defaults.carried = {} -- [name] = { time, items = { { itemID, name, link, icon, quality, classID, count } } }
ns.defaults.asked = {} -- { by, class, faction, realm, item, count, time }, the oldest first

function Requests.when()
	return ns.db.requests
end

---------------------------------------------------------------------------------------------------------------
-- What there is
---------------------------------------------------------------------------------------------------------------

-- What this character carries and can mail, each item once with how many there are.
local function Carried()
	local list, by = {}, {}
	for _, item in ipairs(ns.Never:Free(Items.Bags())) do
		if item.category ~= "junk" then
			local entry = by[item.itemID]
			if not entry then
				entry = { itemID = item.itemID, name = item.name, link = item.link, icon = item.icon, quality = item.quality, classID = item.classID, count = 0 }
				by[item.itemID] = entry
				list[#list + 1] = entry
			end
			entry.count = entry.count + item.count
		end
	end
	return list, by
end

local function WriteDown()
	local me = ns.People:Me()
	if ns.db.requests and me then
		local list = Carried()
		if list[1] or ns.window:IsShown() then -- while logging out the bags can already be gone
			ns.db.carried[me] = { time = time(), items = list }
		end
	end
end
ns:On("WINDOW_HIDDEN", WriteDown)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function() pcall(WriteDown) end)

local function Named(item)
	if item.name == "..." and item.link then -- it wasn't known yet when it was written down
		item.name = C_Item.GetItemInfo(item.link) or item.name
	end
	return item.name
end

local function Same(a, b)
	return strlower(strtrim(a)) == strlower(strtrim(b))
end

-- What I asked for, by item.
local function Mine()
	local list, by = {}, {}
	for _, request in ipairs(ns.db.asked) do
		if request.by == ns.People:Me() then
			list[#list + 1] = request
			by[request.item.itemID] = request
		end
	end
	return list, by
end

-- What others asked for and this character carries: groups by who asked, { name, items = { request entries } }.
local function ForMe()
	local _, carried = Carried()
	local groups, by, count = {}, {}, 0
	for i, request in ipairs(ns.db.asked) do
		local have = carried[request.item.itemID]
		if have and request.by ~= ns.People:Me() and request.faction == UnitFactionGroup("player")
			and (request.realm == GetRealmName() or ns.People:AnyRealm()) then
			local group = by[request.by]
			if not group then
				group = { key = "for:" .. request.by, name = "For " .. request.by, items = {} }
				by[request.by] = group
				groups[#groups + 1] = group
			end
			count = count + 1
			table.insert(group.items, { source = "wanted", name = request.item.name, key = "wanted:" .. request.by .. ":" .. request.item.itemID, request = request, item = request.item, have = have.count })
		end
	end
	return groups, count
end

-- What your other characters carry, by category, each item once: { item, total, on = { { name, count } } }.
local function Elsewhere()
	local entries, count = {}, 0
	local groups = {}
	for _, name in ipairs(ns.People:Mine()) do
		local bags = name ~= ns.People:Me() and ns.db.carried[name]
		for _, item in ipairs(bags and bags.items or {}) do
			local entry = entries[item.itemID]
			if not entry then
				entry = { source = "there", name = item.name, key = "there:" .. item.itemID, item = item, total = 0, on = {} }
				entries[item.itemID] = entry
				local category = Layout.CategoryOf(item.classID, false)
				groups[category] = groups[category] or {}
				table.insert(groups[category], entry)
				count = count + 1
			end
			entry.total = entry.total + item.count
			table.insert(entry.on, { name = name, count = item.count })
		end
	end
	local list = {}
	for _, category in ipairs(Layout.CATEGORIES) do
		local items = groups[category.key]
		if items then
			table.sort(items, function(a, b)
				if Named(a.item) ~= Named(b.item) then
					return a.item.name < b.item.name
				end
				return a.key < b.key
			end)
			for _, entry in ipairs(items) do
				table.sort(entry.on, function(a, b)
					if a.count ~= b.count then
						return a.count > b.count
					end
					return a.name < b.name
				end)
			end
			list[#list + 1] = { key = category.key, name = category.name, items = items }
		end
	end
	return list, count
end

---------------------------------------------------------------------------------------------------------------
-- Asking
---------------------------------------------------------------------------------------------------------------

local function Remove(request)
	for i, other in ipairs(ns.db.asked) do
		if other == request then
			table.remove(ns.db.asked, i)
			return
		end
	end
end

local function Want(entry, count)
	local _, by = Mine()
	local old = by[entry.item.itemID]
	if old then
		old.count, old.time = count, time()
	else
		local item, _, class = entry.item, UnitClass("player")
		table.insert(ns.db.asked, { by = ns.People:Me(), class = class, faction = UnitFactionGroup("player"), realm = GetRealmName(), count = count, time = time(),
			item = { itemID = item.itemID, name = item.name, link = item.link, icon = item.icon, quality = item.quality } })
	end
	ns.window:Refresh()
end

local function AskAmount(entry)
	ns.Question:Ask({ tab = "requests", row = "ask", label = "HOW MANY " .. entry.item.name:upper(), hint = "1 to " .. entry.total, most = 5, text = "",
		what = function() return "Your other characters carry " .. entry.total .. "." end,
		save = function(text)
			local count = tonumber(text)
			if not count or count < 1 or count ~= math.floor(count) then
				UIErrorsFrame:AddMessage("Type a number from 1 to " .. entry.total .. ".", 1, 0.1, 0.1)
				return false
			end
			Want(entry, math.min(count, entry.total))
			return true
		end })
end

local function AskFor(entry)
	if entry.total == 1 then
		Want(entry, 1)
		return
	end
	local _, by = Mine()
	local old, stack = by[entry.item.itemID], C_Item.GetItemMaxStackSizeByID(entry.item.itemID) or 1
	local question = { title = "Ask for " .. entry.item.name .. "?", text = "Your other characters carry " .. entry.total .. "." .. (old and "\nYou asked for " .. old.count .. " already. This replaces it." or "") }
	if stack > 1 and stack < entry.total then
		question[1] = { "A", "One stack, " .. stack, function() Want(entry, stack) end }
	else
		question[1] = { "A", "One", function() Want(entry, 1) end }
	end
	question[2] = { "X", "All " .. entry.total, function() Want(entry, entry.total) end }
	question[3] = { "Y", "Other amount...", function() AskAmount(entry) end }
	ns.Confirm:Ask(question)
end

---------------------------------------------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------------------------------------------

-- Puts what someone asked for on a letter and shows it. You send it yourself.
local function Prepare(by, entries)
	if (Draft:Attached()[1] or Draft:Queued() > 0) and not Same(Draft.to, by) then
		UIErrorsFrame:AddMessage("There are items on the letter you are writing. Send it or take them off first.", 1, 0.1, 0.1)
		return
	end
	if not Same(Draft.to, by) then
		Draft.to, Draft.money, Draft.cod = by, 0, false
	end
	ns.window:SetTab("send")
	local full
	for _, entry in ipairs(entries) do
		local left = entry.request.count
		for _, on in ipairs(Draft:Attached()) do -- pressed twice
			left = left - (on.itemID == entry.item.itemID and on.count or 0)
		end
		local stacks = {}
		for _, item in ipairs(Items.Bags()) do
			if item.itemID == entry.item.itemID and not item.locked then
				stacks[#stacks + 1] = item
			end
		end
		table.sort(stacks, function(a, b)
			if a.count ~= b.count then
				return a.count > b.count
			end
			return a.key < b.key
		end)
		if left > 0 then
			Draft:AddAmount(stacks, left, true)
			full = full or #Draft:Attached() >= Draft.SLOTS
		end
	end
	if full then
		ns:Print("a letter holds " .. Draft.SLOTS .. " items. If something is missing, send this one and go to Requests again.")
	end
	ns:Fire("DRAFT_CHANGED")
	ns.window:SetCategory("items", true)
end

-- Crosses off what went out, also when you put it on the letter by hand.
ns:On("SENT", function(letter)
	for i = #ns.db.asked, 1, -1 do
		local request = ns.db.asked[i]
		if Same(request.by, letter.to) and letter.cod == 0 then
			for _, item in ipairs(letter.items) do
				if item.itemID == request.item.itemID then
					request.count = request.count - item.count
				end
			end
			if request.count <= 0 then
				table.remove(ns.db.asked, i)
			end
		end
	end
end)

ns:On("WINDOW_SHOWN", function()
	if ns.db.requests then
		local groups, count = ForMe()
		if count > 0 then
			ns:Print((#groups == 1 and groups[1].name:gsub("^For ", "") .. " asks" or #groups .. " of your characters ask") .. " for " .. (count == 1 and "something" or count .. " things")
				.. " you carry. It is under Requests.")
		end
	end
end)

---------------------------------------------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------------------------------------------

local forMe, there = {}, {}

function Requests:Side()
	local sending, asking
	forMe, sending = ForMe()
	there, asking = Elsewhere()
	return {
		{ key = "send", name = "To send", note = sending, icon = "Interface\\Icons\\INV_Letter_11" },
		{ key = "ask", name = "Ask for", note = asking, icon = "Interface\\Icons\\INV_Misc_Bag_08" },
		{ key = "mine", name = "I asked for", note = #Mine(), icon = "Interface\\Icons\\INV_Misc_Note_01" },
	}
end

function Requests:Start()
	ns.window:SetCategory(forMe[1] and "send" or "ask", true)
end

function Requests:Close()
	ns.Question:Close()
end

function Requests:Fill(key, flow)
	local page = ns.Question:Page("requests", key)
	if page then
		return page
	elseif key == "send" then
		flow:Set(forMe, "list", "Nobody asked for anything you carry.")
	elseif key == "ask" then
		flow:Set(there, "list", "Nothing is known about your other characters' bags yet.\n\nWhat each carries is written down when it closes a mailbox or logs out.")
	else
		local items = {}
		for _, request in ipairs((Mine())) do
			items[#items + 1] = { source = "mine", name = request.item.name, key = "mine:" .. request.item.itemID, request = request, item = request.item }
		end
		flow:Set(items[1] and { { key = "mine", name = "Waiting", items = items } } or {}, "list", "You asked for nothing with this character.")
	end
end

local function On(entry)
	local words = {}
	for _, one in ipairs(entry.on) do
		words[#words + 1] = one.name .. " " .. one.count
	end
	return table.concat(words, ", ")
end

function Requests:Look(entry)
	local item, _, by = entry.item, Mine()
	local look = { icon = item.icon, quality = item.quality, name = Named(item), color = item.quality and item.quality > 1 and ITEM_QUALITY_COLORS[item.quality] or "text" }
	if entry.source == "there" then
		local old = by[item.itemID]
		look.count, look.left, look.value, look.valueColor, look.tick = entry.total, On(entry), old and old.count .. " asked" or "", "good", old ~= nil
	elseif entry.source == "wanted" then
		local enough = entry.have >= entry.request.count
		look.count, look.left, look.value, look.valueColor = entry.request.count, enough and "You carry " .. entry.have or "You carry only " .. entry.have, enough and "Ready" or "Part", enough and "good" or "dim"
	else
		look.count, look.left = entry.request.count, "Waiting"
	end
	return look
end

local function When(at)
	return date("%d %B, %H:%M", at)
end

function Requests:About(entry, row)
	if row and row.about then
		return { key = row.key, icon = row.icon, name = row.name, lines = { { row.about, nil, "text" } } }
	elseif not entry then
		return { key = "requests", icon = "Interface\\Icons\\INV_Letter_11", name = "Requests", lines = {
			{ "Ask here for something another of your characters carries. When that one opens a mailbox, it shows under \"To send\", and one button puts it on a letter.", nil, "text" }, { "" },
			{ "Only bags count. What is in a bank or bound to a character doesn't show.", nil, "dim" } } }
	end
	local item, lines = entry.item, {}
	local about = { key = entry.key .. (entry.request and entry.request.count or ""), icon = item.icon, quality = item.quality, name = Named(item), lines = lines }
	if entry.source == "there" then
		lines[1] = { "Carried by", nil, "accent" }
		for _, one in ipairs(entry.on) do
			lines[#lines + 1] = { one.name, "x" .. one.count, "text" }
		end
		lines[#lines + 1] = { "" }
		lines[#lines + 1] = { "As it was when each last closed a mailbox or logged out.", nil, "dim" }
	elseif entry.source == "wanted" then
		about.sub = "For " .. entry.request.by
		lines[1] = { "Wanted", tostring(entry.request.count), "text" }
		lines[2] = { "You carry", tostring(entry.have), "text", entry.have < entry.request.count and "bad" or "text" }
		lines[3] = { "" }
		lines[4] = { "Asked " .. When(entry.request.time), nil, "dim" }
	else
		about.sub = "Waiting"
		lines[1] = { "Wanted", tostring(entry.request.count), "text" }
		lines[2] = { "" }
		lines[3] = { "Asked " .. When(entry.request.time), nil, "dim" }
		lines[4] = { "It is crossed off when one of your characters sends it.", nil, "dim" }
	end
	return about
end

local function GroupOf(entry)
	for _, group in ipairs(forMe) do
		if group.items[1].request.by == entry.request.by then
			return group.items
		end
	end
	return { entry }
end

function Requests:Press(key, entry)
	if not entry then
		return
	elseif entry.source == "there" and key == "A" then
		AskFor(entry)
	elseif entry.source == "wanted" and key == "A" then
		Prepare(entry.request.by, { entry })
	elseif entry.source == "wanted" and key == "X" then
		Prepare(entry.request.by, GroupOf(entry))
	elseif entry.source == "mine" and key == "A" then
		Remove(entry.request)
		ns.window:Refresh()
	end
end

function Requests:Hints(entry)
	if not entry then
		return {}
	elseif entry.source == "there" then
		return { { "A", "Ask for it...", click = "LEFT" } }
	elseif entry.source == "wanted" then
		local count = #GroupOf(entry)
		local list = { { "A", "Put on a letter", click = "LEFT" } }
		if count > 1 then
			list[2] = { "X", "Put all " .. count .. " on a letter" }
		end
		return list
	end
	return { { "A", "Take back", click = "LEFT" } }
end

ns:AddTab(Requests)
