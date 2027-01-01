-- The Characters tab: mail that waits on your other characters, as it was when each last stood at a mailbox. The game tells
-- nobody about another character's mail, so every visit writes down what is there, and letters you send to one of your own
-- are added.
local ADDON, ns = ...

local UI, Mail, Panel = ns.UI, ns.Mail, ns.Panel

local Characters = { key = "characters", name = "Characters", order = 40 }
ns.Characters = Characters

ns.defaults.mailboxes = {} -- [name] = { time, class, more, letters = { { sender, subject, title, ..., expires, items } } }

local DAY = 86400
local MOST = 9 -- rows in the column; "All" shows the rest too

function Characters.when()
	return ns.db.elsewhere
end

local function Keep(item)
	return { name = item.name, link = item.link, itemID = item.itemID, icon = item.icon, count = item.count, quality = item.quality }
end

local function KeepAll(items)
	local list = {}
	for i, item in ipairs(items) do
		list[i] = Keep(item)
	end
	return list
end

local function AtMailbox()
	return C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.MailInfo)
end

ns:On("LETTERS_CHANGED", function()
	if not ns.db.elsewhere or not AtMailbox() then
		return
	end
	local letters, now = {}, time()
	for i, letter in ipairs(Mail:Letters()) do
		letters[i] = {
			sender = letter.sender, subject = letter.subject, title = letter.title, kind = letter.kind, word = letter.word, money = letter.money, cod = letter.cod,
			icon = letter.icon, returned = letter.returned, mine = Mail:IsMine(letter), expires = now + math.floor(letter.days * DAY), items = KeepAll(letter.items),
		}
	end
	local _, class = UnitClass("player")
	ns.db.mailboxes[ns.People:Me()] = { time = now, class = class, more = Mail:Hidden(), letters = letters }
end)

-- One of your own characters by name, as it is written in the lists.
local function Own(name)
	name = strlower(strtrim(name))
	for _, list in ipairs({ ns.db.people, ns.db.mailboxes }) do
		for own in pairs(list) do
			if strlower(own) == name then
				return own
			end
		end
	end
end

ns:On("SENT", function(letter)
	local own = ns.db.elsewhere and Own(letter.to)
	if own then
		local box = ns.db.mailboxes[own] or { letters = {} }
		ns.db.mailboxes[own] = box
		table.insert(box.letters, 1, {
			sender = ns.People:Me(), subject = letter.subject, title = letter.subject, kind = letter.cod > 0 and "cod" or "people", money = letter.money, cod = letter.cod,
			mine = false, sent = time(), expires = time() + (letter.cod > 0 and 3 or 30) * DAY, items = KeepAll(letter.items),
		})
	end
end)

-- Every other character with mail, the one whose letters leave first on top: { name, class, time, more, letters }.
function Characters:Boxes()
	local list, now = {}, time()
	for name, box in pairs(ns.db.mailboxes) do
		if name ~= ns.People:Me() then
			local info = ns.db.people[name]
			local entry = { name = name, class = box.class or info and info.class, time = box.time, more = box.more or 0, letters = {} }
			for i, saved in ipairs(box.letters) do
				if saved.expires > now then -- the others are gone by now
					local letter = {} -- a copy, because what is added here must not be saved
					for key, value in pairs(saved) do
						letter[key] = value
					end
					letter.source, letter.key, letter.days = "elsewhere", name .. ":" .. saved.expires .. ":" .. i, (saved.expires - now) / DAY
					letter.owner = entry
					entry.letters[#entry.letters + 1] = letter
				end
			end
			table.sort(entry.letters, function(a, b)
				if a.expires ~= b.expires then
					return a.expires < b.expires
				end
				return a.key < b.key
			end)
			if entry.letters[1] then
				list[#list + 1] = entry
			end
		end
	end
	table.sort(list, function(a, b)
		if a.letters[1].expires ~= b.letters[1].expires then
			return a.letters[1].expires < b.letters[1].expires
		end
		return a.name < b.name
	end)
	return list
end

local boxes = {}

function Characters:Side()
	boxes = self:Boxes()
	local count = 0
	for _, box in ipairs(boxes) do
		count = count + #box.letters
	end
	local list = { { key = "all", name = "All", note = count, icon = "Interface\\Icons\\INV_Letter_15" } }
	for i = 1, math.min(#boxes, MOST) do
		local box = boxes[i]
		list[i + 1] = { key = "who:" .. box.name, name = box.name, note = #box.letters, box = box,
			icon = box.class and "Interface\\Icons\\ClassIcon_" .. box.class or "Interface\\Icons\\INV_Letter_15" }
	end
	return list
end

function Characters:Fill(key, flow)
	local groups = {}
	for _, box in ipairs(boxes) do
		if key == "all" or key == "who:" .. box.name then
			groups[#groups + 1] = { key = box.name, name = box.name, items = box.letters }
		end
	end
	flow:Set(groups, "list", "No mail is waiting on your other characters, as far as this addon has seen.\n\nEach one's mail is written down when you open a mailbox with it.")
end

-- An item's name can have been missing when it was written down.
local function Named(items)
	for _, item in ipairs(items) do
		if item.name == "..." and item.link then
			item.name = C_Item.GetItemInfo(item.link) or item.name
		end
	end
	return items
end

function Characters:Look(letter)
	local first = Named(letter.items)[1]
	local left, soon = Mail.TimeLeft(letter)
	local money = letter.cod > 0 and UI.ShortMoney(letter.cod) .. " to pay, " or letter.money > 0 and UI.ShortMoney(letter.money) .. ", " or ""
	return {
		icon = first and first.icon or letter.money > 0 and Mail.CoinIcon(letter.money) or letter.icon or "Interface\\Icons\\INV_Letter_15",
		count = #letter.items > 1 and "+" .. #letter.items - 1 or first and first.count, quality = first and first.quality,
		name = letter.title, color = first and first.quality and first.quality > 1 and ITEM_QUALITY_COLORS[first.quality] or "text",
		left = money .. (Mail.Source(letter) or letter.sender), value = left, valueColor = soon and "bad" or "dim",
	}
end

local function Seen(box)
	return box.time and date("%d %B, %H:%M", box.time) or "Not yet"
end

local function AboutLetter(letter)
	local left, soon = Mail.TimeLeft(letter)
	local first = letter.items[1]
	local lines = {}
	if first then
		lines[1] = { #letter.items == 1 and "Attached" or #letter.items .. " items attached", nil, "accent" }
		Panel.ItemLines(letter.items, lines)
	else
		lines[1] = { letter.money > 0 and "Only money inside." or "Nothing attached.", nil, "dim" }
	end
	lines[#lines + 1] = { "" }
	lines[#lines + 1] = { letter.mine and "Deleted in" or "Goes back in", left, "dim", soon and "bad" or "text" }
	return {
		key = letter.key, icon = first and first.icon or letter.money > 0 and Mail.CoinIcon(letter.money) or letter.icon or "Interface\\Icons\\INV_Letter_15",
		quality = first and first.quality, name = letter.title, sub = "From " .. letter.sender, lines = lines,
		status = letter.sent and "Sent " .. date("%d %B, %H:%M", letter.sent) or "Waiting for " .. letter.owner.name, statusColor = "dim",
		label = letter.cod > 0 and "Price" or letter.money > 0 and "Money inside" or "",
		value = letter.cod > 0 and UI.Money(letter.cod) or letter.money > 0 and UI.Money(letter.money) or "",
	}
end

function Characters:About(letter, row)
	if row and row.about then
		return { key = row.key, icon = row.icon, name = row.name, lines = { { row.about, nil, "text" } } }
	elseif letter then
		return AboutLetter(letter)
	elseif not boxes[1] then
		return "No mail"
	end
	local box = row and row.box
	local letters, items, money, pay, more, first = 0, 0, 0, 0, 0, nil
	for _, one in ipairs(box and { box } or boxes) do
		letters, more = letters + #one.letters, more + one.more
		for _, each in ipairs(one.letters) do
			items, money, pay = items + #each.items, money + each.money, pay + (each.cod > 0 and 1 or 0)
			first = (not first or each.expires < first.expires) and each or first
		end
	end
	local left, soon = Mail.TimeLeft(first)
	local lines = { { "Items", tostring(items), "text" }, { "First one leaves in", left, "text", soon and "bad" or "text" } }
	if not box then
		lines[#lines + 1] = { "On", first.owner.name, "text" }
	end
	if pay > 0 then
		lines[#lines + 1] = { "Ask for payment", tostring(pay), "text", "bad" }
	end
	if more > 0 then
		lines[#lines + 1] = { "More that didn't fit", tostring(more), "text" }
	end
	lines[#lines + 1] = { "" }
	if box then
		lines[#lines + 1] = { "Mailbox last opened", nil, "dim" }
		lines[#lines + 1] = { Seen(box), nil, "text" }
	else
		lines[#lines + 1] = { "Each as it was when that character last opened a mailbox, with what you sent there since.", nil, "dim" }
	end
	return { key = (row and row.key or "all") .. letters, icon = row and row.icon, name = box and box.name or "Other characters", sub = letters == 1 and "1 letter" or letters .. " letters",
		lines = lines, label = "Money inside", value = UI.Money(money) }
end

function Characters:Press() end

function Characters:Hints()
	return {}
end

ns:AddTab(Characters)
