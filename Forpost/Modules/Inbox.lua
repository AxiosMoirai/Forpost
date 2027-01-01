-- The Inbox tab: your letters by kind. X always takes: everything of the kind you are on, the letters you ticked, or the
-- one you are looking at.
local ADDON, ns = ...

local UI, Mail, Taker, Returner, Panel = ns.UI, ns.Mail, ns.Taker, ns.Returner, ns.Panel

local COINS = { "Interface\\Icons\\INV_Misc_Coin_01", "Interface\\Icons\\INV_Misc_Coin_03", "Interface\\Icons\\INV_Misc_Coin_05" }

-- The coins that fit an amount: gold, silver or copper.
function Mail.CoinIcon(copper)
	return COINS[copper >= 10000 and 1 or copper >= 100 and 2 or 3]
end

local Inbox = { key = "inbox", name = "Inbox", order = 10 }
ns.Inbox = Inbox

local ticked = {} -- [letter id] = true
local groups, hidden = {}, 0

local function InRow(row)
	local list = {}
	for _, group in ipairs(groups) do
		if row and (row.key == "all" or row.key == group.key) then
			for _, letter in ipairs(group.items) do
				list[#list + 1] = letter
			end
		end
	end
	return list
end

local function Takeable(list)
	local some = {}
	for _, letter in ipairs(list) do
		if Mail.CanTake(letter) then
			some[#some + 1] = letter
		end
	end
	return some
end

local function Ticked()
	local list = {}
	for _, letter in ipairs(Mail:Letters()) do
		if ticked[letter.id] then
			list[#list + 1] = letter
		end
	end
	return list
end

-- Letters worth a tick: something to take, or a sender to go back to.
local function CanTick(letter)
	return Mail.CanTake(letter) or ns.db.returnTicked and not Mail:IsMine(letter)
end

-- What the player ticked and can go back, and how many of the ticked ones can't.
local function Returnable()
	local list, stay = {}, 0
	for _, letter in ipairs(Ticked()) do
		if Mail:IsMine(letter) then
			stay = stay + 1
		else
			list[#list + 1] = letter
		end
	end
	return list, stay
end

local function AskReturn()
	local list, stay = Returnable()
	if Taker:IsRunning() or Returner:IsRunning() or not list[1] then
		return
	end
	local text = #list == 1 and "Everything in it goes back to " .. list[1].sender .. "." or "Everything in them goes back to who sent it."
	if stay > 0 then
		text = text .. "\n" .. (stay == 1 and "1 ticked letter has" or stay .. " ticked letters have") .. " nobody to go back to and will stay."
	end
	ns.Confirm:Ask({ title = #list == 1 and "Return this letter?" or "Return " .. #list .. " letters?", text = text,
		{ "A", "Return", function()
			ticked = {}
			Returner:Start(list)
		end } })
end

-- Letters that leave soon and can be taken: the ones marked red.
local function Leaving()
	local list = {}
	for _, letter in ipairs(Mail:Letters()) do
		if Mail.CanTake(letter) and select(2, Mail.TimeLeft(letter)) then
			list[#list + 1] = letter
		end
	end
	return list
end

local function Within()
	return ns.db.soonDays == 1 and "within a day" or "within " .. ns.db.soonDays .. " days"
end

local function Empty()
	local list = {}
	for _, letter in ipairs(Mail:Letters()) do
		if Mail:IsEmpty(letter) then
			list[#list + 1] = letter
		end
	end
	return list
end

local function Letters(count)
	return count == 1 and "1 letter" or count .. " letters"
end

-- Which of the empty letters have words is only known after asking for them. They were read before, so asking changes nothing.
local looking
local function AskClear()
	if looking or Taker:IsRunning() or Returner:IsRunning() then
		return
	end
	local visit, tries = {}, 0
	looking = visit
	local function Look()
		if looking ~= visit then
			return -- the mailbox was closed
		end
		local plain, worded, all = {}, {}, Empty()
		local known = true
		for _, letter in ipairs(all) do
			if Mail:Body(letter) ~= "" then
				worded[#worded + 1] = letter
			else
				plain[#plain + 1] = letter
				known = known and Mail:Asked(letter)
			end
		end
		tries = tries + 1
		if not known and tries < 20 then
			C_Timer.After(0.25, Look)
			return
		end
		looking = nil
		ns.window:Dirty()
		if not all[1] or ns.window:Tab() ~= "inbox" or ns.Letter:IsOpen() or ns.window.optionsSlot:IsShown() or ns.window.confirmSlot:IsShown() then
			return
		end
		local question = { title = "Clear empty letters?", text = "Nothing is left in " .. Letters(#all) .. "." }
		if plain[1] then
			question[1] = { "A", #worded > 0 and "Delete " .. #plain .. " without text" or "Delete", function() Returner:Start(plain, true) end }
		end
		if worded[1] then
			question.text = question.text .. "\n" .. (#worded == #all and (#all == 1 and "It has" or "All have") or #worded .. (#worded == 1 and " has" or " have")) .. " text you may want to keep."
			question[#question + 1] = { "X", #plain > 0 and "Delete all " .. #all or "Delete anyway", function() Returner:Start(all, true) end }
		end
		ns.Confirm:Ask(question)
	end
	ns.window:Dirty()
	Look()
end

-- What X would take now.
local function Target(item, row)
	local list = Ticked()
	if list[1] then
		return Takeable(list), "ticked"
	elseif item then
		return Takeable({ item }), "letter"
	end
	return Takeable(InRow(row)), "row"
end

local function WithMoney()
	local list = {}
	for _, letter in ipairs(Mail:Letters()) do
		if letter.money > 0 and Mail.CanTake(letter) then
			list[#list + 1] = letter
		end
	end
	return list
end

function Inbox:Open()
	ticked = {}
end

function Inbox:Close()
	ticked, looking = {}, nil
end

function Inbox:Side()
	groups, hidden = Mail:Groups()
	local count = 0
	for _, group in ipairs(groups) do
		count = count + #group.items
	end
	local list = { { key = "all", name = "All", note = count, icon = "Interface\\Icons\\INV_Letter_15" } }
	for _, group in ipairs(groups) do
		list[#list + 1] = { key = group.key, name = group.name, note = #group.items, icon = group.icon }
	end
	local money = 0
	for _, letter in ipairs(WithMoney()) do
		money = money + letter.money
	end
	-- With letters ticked, the column has room for what is about those only.
	local free = not next(ticked)
	if money > 0 then
		list[#list + 1] = { key = "gold", name = "Gold only", note = UI.ShortMoney(money), icon = "Interface\\Icons\\INV_Misc_Coin_01", verb = "Take",
			about = "Takes the money out of every letter and leaves the items where they are.",
			action = function() Taker:Start(WithMoney(), { only = "money" }) end }
	end
	local leaving, empty = free and #Leaving() or 0, free and #Empty() or 0
	if leaving > 0 then
		list[#list + 1] = { key = "leaving", name = "Leaving soon", note = leaving, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", verb = "Take",
			about = "Takes everything out of the letters that go back or get deleted " .. Within() .. ".", action = function() Taker:Start(Leaving()) end }
	end
	if empty > 0 then
		list[#list + 1] = { key = "empty", name = "Clear empty", note = looking and "..." or empty, icon = "Interface\\Icons\\INV_Misc_Note_01", verb = "Clear...",
			about = "Deletes letters you have read that have nothing left in them. It asks first, and tells you if some have text.", action = AskClear }
	end
	local back = ns.db.returnTicked and #Returnable() or 0
	if back > 0 then
		list[#list + 1] = { key = "return", name = "Return ticked", note = back, icon = "Interface\\Icons\\INV_Letter_11", verb = "Return...",
			about = "Sends the letters you ticked back to their senders, with everything in them. It asks first.", action = AskReturn }
	end
	return list
end

function Inbox:Fill(key, flow)
	local shown = {}
	for _, group in ipairs(groups) do
		if key == "all" or group.key == key then
			shown[#shown + 1] = group
		end
	end
	local waiting = Mail:Hidden()
	local extra = Returner:IsRunning() and (Returner:Word() .. " %d of %d"):format(Returner:Progress())
		or Taker:IsRunning() and ("Taking %d of %d"):format(Taker:Progress())
		or waiting > 0 and waiting .. " more waiting" or hidden > 0 and hidden .. " filtered out" or nil
	flow:Set(shown, ns.db.view, hidden > 0 and "Your filters hide everything here." or "No mail.", extra)
end

function Inbox:Look(letter)
	local first = letter.items[1]
	local left, soon = Mail.TimeLeft(letter)
	local value, color = "", nil
	if letter.cod > 0 then
		value, color = UI.ShortMoney(letter.cod), "bad"
	elseif letter.money > 0 then
		value, color = UI.ShortMoney(letter.money), "good"
	elseif ns.db.view == "list" and (soon or #letter.items == 0) or soon then
		value, color = left, soon and "bad" or "dim"
	end
	return {
		icon = first and first.icon or letter.money > 0 and Mail.CoinIcon(letter.money) or letter.icon or "Interface\\Icons\\INV_Letter_15",
		count = #letter.items > 1 and "+" .. #letter.items - 1 or first and first.count, quality = first and first.quality,
		name = letter.title, color = letter.read and "dim" or first and first.quality and first.quality > 1 and ITEM_QUALITY_COLORS[first.quality] or "text",
		left = Mail.Source(letter) and Mail.Source(letter) .. (soon and "" or ", stays " .. left) or letter.sender, value = value, valueColor = color,
		dim = letter.read and not Mail.IsFull(letter), tick = ticked[letter.id], mark = ticked[letter.id] and (Mail.CanTake(letter) and "Take" or "Tick") or nil,
	}
end

local function AboutLetter(letter)
	local left, soon = Mail.TimeLeft(letter)
	local first = letter.items[1]
	local lines = {}
	if letter.items[1] then
		lines[1] = { #letter.items == 1 and "Attached" or #letter.items .. " items attached", nil, "accent" }
		Panel.ItemLines(letter.items, lines)
	else
		lines[1] = { letter.money > 0 and "Only money inside." or "Nothing attached.", nil, "dim" }
	end
	lines[#lines + 1] = { "" }
	lines[#lines + 1] = { Mail:IsMine(letter) and "Deleted in" or "Goes back in", left, "dim", soon and "bad" or "text" }
	local note = ns.People:Note(letter.sender)
	if note then
		lines[#lines + 1] = { "" }
		lines[#lines + 1] = { "Your note on " .. letter.sender, nil, "accent" }
		lines[#lines + 1] = { note, nil, "text" }
	end
	return {
		key = letter.key, icon = first and first.icon or letter.money > 0 and Mail.CoinIcon(letter.money) or letter.icon, quality = first and first.quality,
		name = letter.title, sub = letter.sender, lines = lines,
		status = letter.cod > 0 and "You have to pay for this" or letter.gm and "From a Game Master" or letter.returned and "Came back to you" or not letter.read and "Not read yet" or "Read",
		statusColor = (letter.cod > 0 or letter.gm) and "bad" or not letter.read and "good" or "dim",
		label = letter.cod > 0 and "Price" or letter.money > 0 and "Money inside" or "",
		value = letter.cod > 0 and UI.Money(letter.cod) or letter.money > 0 and UI.Money(letter.money) or "",
		valueColor = letter.cod > GetMoney() and "bad" or "text",
	}
end

local function AboutRow(row)
	if row.about then
		return { key = row.key, icon = row.icon, name = row.name, lines = { { row.about, nil, "text" } } }
	end
	local list = InRow(row)
	local money, items, lines, pay = 0, 0, {}, 0
	for _, letter in ipairs(list) do
		if Mail.CanTake(letter) then
			money, items = money + letter.money, items + #letter.items
		end
		pay = pay + (letter.cod > 0 and 1 or 0)
	end
	local soon
	for _, letter in ipairs(list) do
		if not soon or letter.days < soon.days then
			soon = letter
		end
	end
	lines[1] = { "Items to take", tostring(items), "text" }
	if pay > 0 then
		lines[#lines + 1] = { "Ask for payment", tostring(pay), "text", "bad" }
	end
	if soon then
		local left, short = Mail.TimeLeft(soon)
		lines[#lines + 1] = { "First one leaves in", left, "text", short and "bad" or "text" }
	end
	lines[#lines + 1] = { "Free bag slots", tostring(ns.Items.FreeSlots()), "text", ns.Items.FreeSlots() < items and "bad" or "text" }
	if Mail:Hidden() > 0 then
		lines[#lines + 1] = { "" }
		lines[#lines + 1] = { "The mailbox shows only so many letters. " .. Mail:Hidden() .. " more come in once there is room.", nil, "dim" }
	end
	return {
		key = row.key .. #list, icon = row.icon, name = row.key == "all" and "All letters" or row.name, sub = #list == 1 and "1 letter" or #list .. " letters",
		lines = lines, label = "Money inside", value = UI.Money(money),
	}
end

function Inbox:About(letter, row)
	if letter then
		return AboutLetter(letter)
	elseif row and not (row.key == "all" and #InRow(row) == 0) then
		return AboutRow(row)
	end
	return "No mail"
end

-- Asks for the money of a cash on delivery letter, and takes what it paid for.
function Inbox:AskPay(letter, slot)
	if letter.cod > GetMoney() then
		UIErrorsFrame:AddMessage(ERR_NOT_ENOUGH_MONEY, 1, 0.1, 0.1)
		return
	end
	ns.Confirm:Ask({
		title = "Pay " .. letter.sender .. "?", text = "This costs " .. UI.Money(letter.cod) .. "\nfor " .. (#letter.items == 1 and letter.items[1].name or #letter.items .. " items"),
		{ "A", "Pay and take", function()
			Taker:Start({ letter }, { paid = letter.id, only = slot })
		end },
	})
end

function Inbox:Press(key, letter, row)
	if key == "X" then
		if Taker:IsRunning() then
			Taker:Stop()
			return
		elseif Returner:IsRunning() then
			Returner:Stop()
			return
		end
		local list, what = Target(letter, row)
		if list[1] then
			Taker:Start(list)
			ticked = {}
		elseif what == "letter" and letter.cod > 0 then
			self:AskPay(letter)
		end
	elseif key == "A" and letter then
		ns.Letter:Open(letter)
	elseif key == "Y" and letter and CanTick(letter) then
		ticked[letter.id] = not ticked[letter.id] or nil
		ns.window:Refresh()
	end
end

function Inbox:Hints(letter, row)
	local list = {}
	if letter then
		list[1] = { "A", "Open", click = "LEFT" }
	end
	if Taker:IsRunning() or Returner:IsRunning() then
		list[#list + 1] = { "X", "Stop" }
	else
		local some, what = Target(letter, row)
		if some[1] then
			list[#list + 1] = { "X", what == "letter" and "Take" or what == "ticked" and "Take " .. #some .. " ticked" or "Take all " .. #some, click = what == "letter" and "RIGHT" or nil }
		elseif letter and letter.cod > 0 then
			list[#list + 1] = { "X", "Pay..." }
		end
	end
	if letter and CanTick(letter) then
		list[#list + 1] = { "Y", ticked[letter.id] and "Untick" or "Tick" }
	end
	return list
end

ns:AddTab(Inbox)

-- What Options say to take as the mailbox opens, once its letters are there.
local waiting
ns:On("WINDOW_SHOWN", function() waiting = ns.Options:Value("autoTake") ~= "off" end)
ns:On("WINDOW_HIDDEN", function() waiting = nil end)
ns:On("LETTERS_CHANGED", function()
	if waiting and ns.window:IsShown() and #Mail:Letters() > 0 then
		waiting = nil
		local list = {}
		for _, letter in ipairs(Mail:Letters()) do
			if ns.Options:Value("autoTake") == "all" or letter.kind == "sold" and letter.money > 0 then
				list[#list + 1] = letter
			end
		end
		Taker:Start(list)
	end
end)

-- One line in the chat when the mailbox opens with letters in it that leave soon.
ns.defaults.tellSoon = true
local untold
ns:On("WINDOW_SHOWN", function() untold = true end)
ns:On("WINDOW_HIDDEN", function() untold = nil end)
ns:On("LETTERS_CHANGED", function()
	if untold and ns.window:IsShown() and #Mail:Letters() > 0 then
		untold = nil
		local count = #Leaving()
		if ns.db.tellSoon and count > 0 then
			ns:Print(Letters(count) .. (count == 1 and " with something in it leaves " or " with something in them leave ") .. Within() .. ".")
		end
	end
end)
