-- The History tab: what you took out of the mailbox and what you sent, newest first. Kept per character.
-- Nothing is written down until the game shows that it happened.
local ADDON, ns = ...

local UI, Mail, Panel = ns.UI, ns.Mail, ns.Panel

local History = { key = "history", name = "History", order = 30 }
ns.History = History

function History.when()
	return ns.db.keepHistory
end

local MOST = 400 -- letters kept; the oldest go first

-- ForpostLog = { entries = { newest last } }, an entry: { type = "got" | "sent", time, who, subject, money, cod, items }
local function Log()
	if type(ForpostLog) ~= "table" or type(ForpostLog.entries) ~= "table" then
		ForpostLog = { entries = {} }
	end
	return ForpostLog
end

local function Add(entry)
	local entries = Log().entries
	entry.time = time()
	entries[#entries + 1] = entry
	while #entries > MOST do
		table.remove(entries, 1)
	end
	return entry
end

local function Keep(item)
	return { name = item.name, link = item.link, itemID = item.itemID, icon = item.icon, count = item.count, quality = item.quality }
end

local open = {} -- [letter id] = its entry, so that everything out of one letter is one entry
ns:On("WINDOW_HIDDEN", function() open = {} end)

ns:On("TOOK", function(letter, item, copper)
	if not ns.db.keepHistory then
		return
	end
	local entry = open[letter.id]
	if not entry then
		entry = Add({ type = "got", who = letter.sender, subject = letter.title, how = Mail.Source(letter), money = 0, cod = letter.cod, items = {} })
		open[letter.id] = entry
	end
	entry.money = entry.money + copper
	if item then
		table.insert(entry.items, Keep(item))
	end
end)

ns:On("SENT", function(letter)
	if not ns.db.keepHistory then
		return
	end
	local items = {}
	for i, item in ipairs(letter.items) do
		items[i] = Keep(item)
	end
	Add({ type = "sent", who = letter.to, subject = letter.subject, money = letter.money, cod = letter.cod, items = items })
	if ns.Sent.IsOn() then
		ns.Sent:Add({ type = "sent", time = time(), from = ns.People:Me(), who = letter.to, subject = letter.subject, body = letter.body ~= "" and letter.body or nil,
			money = letter.money, cod = letter.cod, items = CopyTable(items) })
	end
end)

local ROWS = {
	{ key = "all", name = "All", icon = "Interface\\Icons\\INV_Misc_Book_09" },
	{ key = "got", name = "Received", icon = "Interface\\Icons\\INV_Letter_15" },
	{ key = "sent", name = "Sent", icon = "Interface\\Icons\\INV_Letter_11" },
	{ key = "together", name = "Sent by all", icon = "Interface\\Icons\\INV_Misc_GroupLooking", when = ns.Sent.IsOn },
}
local SHOWN = 300 -- of the long list: Search finds the rest

local opened, from -- the entry whose items show, and its key in the list

local function InRow(key)
	local list = {}
	local entries = key == "together" and ns.Sent.IsOn() and ns.db.sentMail or key ~= "together" and Log().entries or {}
	for i = #entries, 1, -1 do
		if key == "all" or key == "together" or entries[i].type == key then
			list[#list + 1] = entries[i]
		end
	end
	return list
end

function History:Side()
	local list = {}
	for _, row in ipairs(ROWS) do
		if not row.when or row.when() then
			list[#list + 1] = { key = row.key, name = row.name, icon = row.icon, note = #InRow(row.key) }
		end
	end
	return list
end

local function Day(at)
	if date("%x", at) == date("%x") then
		return "Today"
	elseif date("%x", at) == date("%x", time() - 86400) then
		return "Yesterday"
	end
	return date("%d %B", at)
end

function History:Open()
	opened = nil
end

function History:Back()
	if opened then
		opened = nil
		ns.window:FocusOn(from)
		return true
	end
end

function History:Leave()
	return opened and "Back" or nil
end

function History.Item(entry, i)
	return { source = "entry", key = "entry:" .. entry.time .. ":" .. entry.who .. ":" .. i, name = entry.subject, entry = entry }
end

-- One entry with everything that was in it, from the Search tab too.
function History:Show(entry, key)
	if ns.window:Tab() ~= "history" then
		ns.window:SetTab("history")
		ns.window:SetCategory("together", true)
	end
	opened, from = entry, key
	ns.window:FocusOn("line:1")
end

local lastRow
function History:Fill(key, flow)
	if key ~= lastRow then
		opened, lastRow = nil, key
	end
	if opened then
		local items = {}
		for i, item in ipairs(opened.items) do
			items[i] = { source = "line", key = "line:" .. i, name = item.name, item = item }
		end
		flow:Set({ { key = "opened", name = opened.subject, items = items } }, "list", "")
		return
	end
	local groups, last = {}, nil
	for i, entry in ipairs(InRow(key)) do
		if i > SHOWN then
			break
		end
		local day = Day(entry.time)
		if not last or last.name ~= day then
			last = { key = day, name = day, items = {} }
			groups[#groups + 1] = last
		end
		table.insert(last.items, History.Item(entry, i))
	end
	flow:Set(groups, ns.db.view, "Nothing yet. What you take and send is written down here.")
end

function History:Look(item)
	if item.source == "line" then
		local thing = item.item
		return { icon = thing.icon, count = thing.count, quality = thing.quality, name = thing.name, color = thing.quality and ITEM_QUALITY_COLORS[thing.quality] or "text" }
	end
	local entry = item.entry
	local first = entry.items[1]
	local sent = entry.type == "sent"
	return {
		icon = first and first.icon or entry.money > 0 and Mail.CoinIcon(entry.money) or "Interface\\Icons\\INV_Letter_15",
		count = #entry.items > 1 and "+" .. #entry.items - 1 or first and first.count, quality = first and first.quality,
		name = entry.subject, color = first and first.quality and ITEM_QUALITY_COLORS[first.quality] or "text",
		left = entry.how and entry.how .. date(", %H:%M", entry.time) or entry.from and entry.from .. " to " .. entry.who or (sent and "To " or "From ") .. entry.who, value = entry.money > 0 and (sent and "- " or "") .. UI.ShortMoney(entry.money) or "", valueColor = sent and "bad" or "good",
	}
end

function History:About(item, row)
	if row and row.about then
		return { key = row.key, icon = row.icon, name = row.name, lines = { { row.about, nil, "text" } } }
	elseif item then
		local entry = item.entry or opened
		local first = entry.items[1]
		local lines = Panel.ItemLines(entry.items, first and { { entry.type == "sent" and "Sent along" or "Taken out", nil, "accent" } } or { { "No items.", nil, "dim" } })
		if entry.cod > 0 then
			lines[#lines + 1] = { "" }
			lines[#lines + 1] = { entry.type == "sent" and "You asked for" or "You paid", UI.Money(entry.cod), "dim", "text" }
		end
		if entry.body then
			lines[#lines + 1] = { "" }
			lines[#lines + 1] = { "Text", nil, "accent" }
			lines[#lines + 1] = { #entry.body > 160 and ns.Forward.Fit(entry.body, 160) .. "..." or entry.body, nil, "text" }
		end
		return {
			key = item.key, icon = first and first.icon or entry.money > 0 and Mail.CoinIcon(entry.money) or "Interface\\Icons\\INV_Letter_15", quality = first and first.quality,
			name = entry.subject, sub = entry.who, status = entry.from and "Sent by " .. entry.from or entry.type == "sent" and "You sent this" or "You received this", statusColor = entry.type == "sent" and "dim" or "good",
			lines = lines, label = "Money", value = UI.Money(entry.money), note = date("%d %B, %H:%M", entry.time),
		}
	end
	if row and row.key == "together" then
		local count = #ns.db.sentMail
		return { key = "together" .. count, icon = row.icon, name = "Sent by all", sub = "Of every character", lines = {
			{ "Holds the last " .. ns.Sent.MOST .. " letters." .. (count > SHOWN and " The newest " .. SHOWN .. " show here, and Search finds the rest." or ""), nil, "text" } } }
	end
	local got, sent = 0, 0
	for _, entry in ipairs(Log().entries) do
		if entry.type == "sent" then
			sent = sent + entry.money
		else
			got = got + entry.money
		end
	end
	return { key = "history", icon = "Interface\\Icons\\INV_Misc_Book_09", name = "History", sub = "Of this character", lines = {
		{ "Money received", UI.Money(got), "text", "good" }, { "Money sent", UI.Money(sent), "text", "text" }, { "" },
		{ "Holds the last " .. MOST .. " letters.", nil, "dim" } } }
end

-- Shows an item to others. With a chat box open, the link goes in there. Opening one ourselves would make the game block the
-- controller later, so without one it is sent as a line of its own, where the player says.
function History.Share(item)
	if not item.link or not item.link:find("|H", 1, true) then
		UIErrorsFrame:AddMessage("There is no link for this item.", 1, 0.1, 0.1)
		return
	end
	local chat = ACTIVE_CHAT_EDIT_BOX
	if type(chat) == "table" and chat.Insert then
		chat:Insert(item.link)
		return
	elseif C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
		UIErrorsFrame:AddMessage("The game doesn't let addons write in the chat right now.", 1, 0.1, 0.1)
		return
	end
	local function To(where)
		return function() (C_ChatInfo.SendChatMessage or SendChatMessage)(item.link, where) end
	end
	local question = { title = "Link it in the chat?", text = item.name .. "\nOthers can see this right away.", { "A", "Say", To("SAY") } }
	if IsInGroup() then
		question[#question + 1] = { "X", IsInRaid() and "Raid" or "Party", To(IsInRaid() and "RAID" or "PARTY") }
	end
	if IsInGuild() then
		question[#question + 1] = { "Y", "Guild", To("GUILD") }
	end
	ns.Confirm:Ask(question)
end

local function CanWrite(entry)
	return entry.type == "sent" or not entry.how
end

function History:Press(key, item)
	if not item then
		return
	elseif item.source == "line" then
		if key == "A" then
			History.Share(item.item)
		end
		return
	end
	local entry = item.entry
	if key == "A" and entry.items[1] then
		self:Show(entry, item.key)
	elseif key == "X" and CanWrite(entry) then
		ns.Send:To(entry.who)
	elseif key == "Y" then
		ns.Confirm:Ask({ title = "Remove this entry?", text = entry.subject .. "\nOnly the entry goes, nothing else.", { "A", "Remove", function()
			ns.Sent:Remove(entry)
			for i, other in ipairs(Log().entries) do
				if other == entry then
					table.remove(Log().entries, i)
					break
				end
			end
			ns.window:Refresh()
		end } })
	end
end

function History:Hints(item)
	local list = {}
	if item and item.source == "line" then
		return { { "A", "Link in chat...", click = "LEFT" } }
	elseif item then
		if item.entry.items[1] then
			list[1] = { "A", "Open", click = "LEFT" }
		end
		if CanWrite(item.entry) then
			list[#list + 1] = { "X", "Write to them" }
		end
		list[#list + 1] = { "Y", "Remove" }
	end
	return list
end

ns:AddTab(History)
