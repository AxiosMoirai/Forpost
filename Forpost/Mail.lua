-- The letters in the mailbox, and the engine that empties them.
--
-- TakeInboxMoney, TakeInboxItem, ReturnInboxItem and DeleteInboxItem are called as globals when they are needed, never kept
-- in a local: other addons listen to them there.
local ADDON, ns = ...

local Items = ns.Items

local Mail = {}
ns.Mail = Mail

local SLOTS = ATTACHMENTS_MAX_RECEIVE or 16
local DAY = 86400

-- The categories of the inbox, in display order.
Mail.KINDS = {
	{ key = "sold", name = "Sold", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
	{ key = "bought", name = "Bought", icon = "Interface\\Icons\\INV_Misc_Bag_10" },
	{ key = "unsold", name = "Unsold", icon = "Interface\\Icons\\INV_Misc_Bag_08" },
	{ key = "cod", name = "To pay", icon = "Interface\\Icons\\INV_Misc_Coin_05" },
	{ key = "people", name = "Players", icon = "Interface\\Icons\\INV_Letter_15" },
	{ key = "other", name = "Other", icon = "Interface\\Icons\\INV_Misc_Note_01" },
}

---------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------

-- The auction house writes its subjects from these texts of the game, in every language: "Auction expired: %s".
local SUBJECTS = {}
for name, kind in pairs({ AUCTION_SOLD_MAIL_SUBJECT = "sold", AUCTION_WON_MAIL_SUBJECT = "bought", AUCTION_EXPIRED_MAIL_SUBJECT = "unsold",
	AUCTION_REMOVED_MAIL_SUBJECT = "unsold", AUCTION_OUTBID_MAIL_SUBJECT = "unsold", AUCTION_INVOICE_MAIL_SUBJECT = "sold" }) do
	local text = _G[name]
	if type(text) == "string" and text:find("%s", 1, true) then
		text = text:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%%%s", "(.+)"):gsub("%%s", "(.+)")
		SUBJECTS[#SUBJECTS + 1] = { "^" .. text .. "$", kind, name:find("OUTBID") and "Outbid" or name:find("EXPIRED") and "Expired" or name:find("REMOVED") and "Cancelled" or nil }
	end
end

local INVOICES = { seller = "sold", seller_temp_invoice = "sold", buyer = "bought" }

local function Kind(letter)
	for _, entry in ipairs(SUBJECTS) do
		local item = letter.subject:match(entry[1])
		if item then
			return entry[2], item, entry[3]
		end
	end
	local invoice, item = GetInboxInvoiceInfo(letter.index)
	if INVOICES[invoice] then
		return INVOICES[invoice], item, nil
	end
	return letter.cod > 0 and "cod" or (letter.canReply or letter.returned) and "people" or "other"
end

local function ReadItems(index)
	local list = {}
	for slot = 1, SLOTS do
		if HasInboxItem(index, slot) then -- the count in the header can't be trusted, so look at each place
			local name, itemID, icon, count, quality, usable = GetInboxItem(index, slot)
			list[#list + 1] = {
				source = "letter", index = index, attach = slot, itemID = itemID, name = name or "...", icon = icon or Items.UNKNOWN_ICON,
				count = count or 1, quality = quality, isUsable = usable, link = GetInboxItemLink(index, slot),
			}
			if itemID then
				Items.waiting[itemID] = not C_Item.GetItemInfo(itemID) or nil
			end
		end
	end
	return list
end

local function ReadLetter(index)
	local _, stationery, sender, subject, money, cod, days, _, wasRead, returned, _, canReply, isGM = GetInboxHeaderInfo(index)
	local letter = {
		index = index, sender = sender or UNKNOWN or "Unknown", subject = subject or "", money = money or 0, cod = cod or 0, days = days or 0,
		read = wasRead and true or false, returned = returned and true or false, canReply = canReply and sender and true or false,
		gm = isGM and true or false, icon = stationery, items = ReadItems(index),
	}
	letter.expires = GetTime() + letter.days * DAY
	letter.kind, letter.about, letter.word = Kind(letter)
	letter.title = letter.about or letter.subject ~= "" and letter.subject or letter.items[1] and letter.items[1].name or "No subject"
	return letter
end

local letters = {} -- in the game's order: the newest first
local nextID = 1
local stale = true
local emptied -- the place of the letter we just took the last thing from: it is about to leave the list

-- Letters have no name of their own and move up when one leaves, so each gets an id that stays with it: from the last to
-- the first, a letter is the one it was if sender and subject agree.
local function KeepIDs(old, new)
	if emptied and #new < #old then
		table.remove(old, emptied)
	end
	emptied = nil
	local from = #old
	for i = #new, 1, -1 do
		local letter = new[i]
		for k = from, 1, -1 do
			if old[k].sender == letter.sender and old[k].subject == letter.subject and math.abs(old[k].expires - letter.expires) < 3600 then
				letter.id, from = old[k].id, k - 1
				break
			end
		end
		if not letter.id then
			letter.id, nextID = nextID, nextID + 1
		end
		letter.key = "letter:" .. letter.id
	end
end

-- All letters the game has loaded.
function Mail:Letters()
	if stale then
		stale = false
		local new = {}
		for index = 1, (GetInboxNumItems()) do
			new[index] = ReadLetter(index)
		end
		KeepIDs(letters, new)
		letters = new
	end
	return letters
end

function Mail:Find(id)
	for _, letter in ipairs(self:Letters()) do
		if letter.id == id then
			return letter
		end
	end
end

-- Letters that wait on the server because the mailbox shows only so many at a time.
function Mail:Hidden()
	local shown, total = GetInboxNumItems()
	return math.max(0, (total or shown) - shown)
end

function Mail.IsFull(letter)
	return letter.money > 0 or #letter.items > 0
end

-- Whether "take" without a question may empty it.
function Mail.CanTake(letter)
	return Mail.IsFull(letter) and letter.cod == 0 and not letter.gm
end

ns.defaults.soonDays = 3

-- "3 days", "5 hours": how long it stays, and whether that is short.
function Mail.TimeLeft(letter)
	if letter.days >= 1 then
		local days = math.floor(letter.days)
		return days == 1 and "1 day" or days .. " days", letter.days < ns.db.soonDays
	end
	local hours = math.floor(letter.days * 24)
	return hours < 1 and "Under 1 hour" or hours == 1 and "1 hour" or hours .. " hours", true
end

-- What to put under its name in a list: the auction house needs no naming, its letters say what became of the item.
local WORDS = { sold = "Sold", bought = "Bought", unsold = "Not sold" }
function Mail.Source(letter)
	return letter.word or WORDS[letter.kind]
end

-- What the letter says. The game counts it as read from then on, so only call this for a letter that is open.
-- Asking makes the game report a change of the mailbox, and we draw the open letter again after a change. So for a letter
-- without words, asking at every drawing would never end. Each letter is asked for its words a few times at most, in case
-- they are still on their way, and then never again during this visit.
local ASKS, ASK_AGAIN = 3, 0.7 -- how often, and seconds between
local bodies = {} -- [letter id] = { text, asked, at }

function Mail:Body(letter)
	local body = bodies[letter.id]
	if not body then
		body = { text = "", asked = 0, at = -ASK_AGAIN }
		bodies[letter.id] = body
	end
	if body.text == "" and body.asked < ASKS and GetTime() - body.at >= ASK_AGAIN then
		body.asked, body.at = body.asked + 1, GetTime() -- first, because the answer can come before the call is over
		ns:Step("Asked for the words of a letter")
		body.text = GetInboxText(letter.index) or ""
		if body.text == "" and body.asked < ASKS then
			C_Timer.After(ASK_AGAIN + 0.05, function() ns:Fire("TAKING") end) -- draws the open letter again
		end
	end
	return body.text
end

-- True once we asked for its words as often as we will, so that "none" can be believed.
function Mail:Asked(letter)
	local body = bodies[letter.id]
	return body ~= nil and body.asked >= ASKS and GetTime() - body.at >= ASK_AGAIN
end

-- The bill of an auction: rows of { label, copper or text }, or nil.
function Mail:Bill(letter)
	local kind, item, player, bid, buyout, deposit, cut, _, hour, minute, count = GetInboxInvoiceInfo(letter.index)
	if not INVOICES[kind] then
		return nil
	end
	bid, deposit, cut = bid or 0, deposit or 0, cut or 0
	local rows = { { kind == "buyer" and "You bought" or "You sold", (item or letter.about or "") .. (count and count > 1 and "  x" .. count or "") } }
	if player and player ~= "" then
		rows[2] = { kind == "buyer" and "From" or "To", player }
	end
	if kind == "buyer" then
		rows[#rows + 1] = { "You paid", bid }
	else
		rows[#rows + 1] = { "Price", bid }
		rows[#rows + 1] = { "Deposit back", deposit }
		rows[#rows + 1] = { "Auction house cut", -cut }
		rows[#rows + 1] = { kind == "seller" and "You get" or "You will get", bid + deposit - cut, true }
		if kind == "seller_temp_invoice" and hour then
			rows[#rows + 1] = { "The money comes at", ("%d:%02d"):format(hour, minute or 0) }
		end
	end
	return rows
end

local ORDERS = {
	expires = function(a, b) return a.days < b.days end,
	sender = function(a, b) return a.sender < b.sender end,
	money = function(a, b) return a.money > b.money end,
}

-- The letters the options let through, sorted, as groups by kind.
function Mail:Groups()
	local list, hidden = {}, 0
	for i, letter in ipairs(self:Letters()) do
		letter.place = i
		if ns.db.show == "unread" and letter.read or ns.db.show == "full" and not self.IsFull(letter) then
			hidden = hidden + 1
		else
			list[#list + 1] = letter
		end
	end
	local before = ORDERS[ns.db.order]
	if before then
		table.sort(list, function(a, b)
			if before(a, b) then
				return true
			elseif before(b, a) then
				return false
			end
			return a.place < b.place
		end)
	end
	local groups = {}
	for _, kind in ipairs(self.KINDS) do
		local group = { key = kind.key, name = kind.name, icon = kind.icon, items = {} }
		for _, letter in ipairs(list) do
			if letter.kind == kind.key then
				table.insert(group.items, letter)
			end
		end
		if group.items[1] then
			groups[#groups + 1] = group
		end
	end
	return groups, hidden
end

---------------------------------------------------------------------------------------------------------------
-- Taking what is in them
---------------------------------------------------------------------------------------------------------------

local Taker = {}
ns.Taker = Taker

local PAUSE = 0.15 -- seconds between two takes, as in the game's own "Open all"
local PATIENCE = 4 -- seconds to wait for one before going on without it

local emptiedByUs = {} -- [letter id] = until when to look whether it stayed behind, see "Clearing" below
local passedOn = {} -- [letter id] = its words, once a forwarded letter with the very same words was sent
local sweeper = CreateFrame("Frame")
sweeper:Hide()

local back -- the letters going back: { ids = the ones to go, total, done, wait, await = id, at }
local run -- { ids, total, paid, skip, wait, await, money, items, letters, full }
local worker = CreateFrame("Frame")
worker:Hide()

local function Pending()
	return C_Mail.IsCommandPending and C_Mail.IsCommandPending() or false
end

-- Whether the game is still busy with something else in the mailbox. It can go on saying so for good after an answer got
-- lost, so after a while we try anyway instead of waiting without end.
local function MustWait(job)
	if not Pending() then
		job.busy = nil
		return false
	end
	job.busy = job.busy or GetTime()
	return GetTime() - job.busy < PATIENCE
end

function Taker:IsRunning()
	return run ~= nil
end

-- How many letters are done, and of how many.
function Taker:Progress()
	return run and run.letters or 0, run and run.total or 0
end

local function Finish(why)
	local done = run
	run = nil
	ns:Step(("Stopped taking: %d items, %s"):format(done.items, done.refused and "something refused" or "all as asked"))
	stale = true
	worker:Hide()
	if done.money > 0 or done.items > 0 then
		local got = {}
		if done.money > 0 then got[1] = ns.UI.Money(done.money) end
		if done.items > 0 then got[#got + 1] = done.items == 1 and "1 item" or done.items .. " items" end
		ns:Print("took " .. table.concat(got, " and ") .. " out of " .. (done.letters == 1 and "1 letter." or done.letters .. " letters."))
	end
	if done.refused and not why then
		ns:Print("the game didn't hand over everything. Try again in a moment, or close the mailbox and open it again.")
	end
	if why or done.full then
		ns:Print(why or "your bags have no more room, so some items are still in the mailbox.")
	end
	ns:Fire("TAKING")
end

function Taker:Stop(why)
	if run then
		Finish(why)
	end
end

local function Room(item)
	return Items.FreeSlots() > (ns.db.keepFree or 0) or Items.FitsOnStacks(item.itemID, item.count)
end

-- The next thing to take: a letter, and an item or nil for its money. Works from the oldest letter up, so that letters
-- which leave the list don't move the ones that are still to come.
local function Next()
	local list = Mail:Letters()
	for i = #list, 1, -1 do
		local letter = list[i]
		if run.ids[letter.id] and not run.skip[letter.id] and (Mail.CanTake(letter) or run.paid == letter.id) then
			if letter.money > 0 and (not run.only or run.only == "money") then
				return letter
			end
			for _, item in ipairs(letter.items) do
				if not run.skip[letter.id .. ":" .. item.attach] and (not run.only or run.only == item.attach) then
					if Room(item) then
						return letter, item
					end
					run.full = true
				end
			end
		end
	end
end

local function Arrived()
	local wait = run.await
	local letter = Mail:Find(wait.id)
	if not letter then
		return true
	elseif wait.item then
		for _, item in ipairs(letter.items) do
			if item.attach == wait.item.attach then
				return false
			end
		end
		return true
	end
	return letter.money == 0
end

local function Count()
	local wait = run.await
	if wait.item then
		run.items = run.items + 1
	else
		run.money = run.money + wait.money
	end
	if not run.seen[wait.id] then
		run.seen[wait.id] = true
		run.letters = run.letters + 1
	end
	ns:Fire("TOOK", wait.letter, wait.item, not wait.item and wait.money or 0)
	local letter = Mail:Find(wait.id)
	if letter and not Mail.IsFull(letter) then
		emptiedByUs[wait.id] = GetTime() + 10
		sweeper:Show()
	end
end

worker:SetScript("OnUpdate", function(_, elapsed)
	run.wait = run.wait - elapsed
	if run.wait > 0 then
		return
	end
	run.wait = PAUSE
	if run.await then
		if GetTime() - run.await.at > 0.5 then
			stale = true -- look for ourselves, in case the game's report got lost
		end
		if Arrived() then
			Count()
			run.await = nil
			ns:Fire("TAKING")
		elseif GetTime() - run.await.at > PATIENCE then -- it won't come: leave it and go on
			run.refused = true
			run.skip[run.await.item and run.await.id .. ":" .. run.await.item.attach or run.await.id] = true
			run.await, emptied = nil, nil
		else
			return
		end
	end
	if MustWait(run) then
		return
	end
	local busy, who = ns.MailPartners:Busy()
	if busy then
		Finish((who or "something else") .. " is emptying the mailbox now, so this stopped.")
		return
	end
	local letter, item = Next()
	if not letter then
		Finish()
		return
	end
	run.await = { id = letter.id, letter = letter, item = item, money = letter.money, at = GetTime() }
	if #letter.items + (letter.money > 0 and 1 or 0) == 1 then
		emptied = letter.index
	end
	if item then
		ns.MailPartners:Take(function() TakeInboxItem(letter.index, item.attach) end)
	else
		ns.MailPartners:Take(function() TakeInboxMoney(letter.index) end)
	end
end)

-- list: the letters to empty. more.paid: the player agreed to pay for this one. more.only: just this attachment of it.
function Taker:Start(list, more)
	if run or ns.Returner:IsRunning() then
		return
	end
	local busy, who = ns.MailPartners:Busy()
	if busy then
		ns:Print((who or "something else") .. " is emptying the mailbox right now.")
		return
	end
	run = { ids = {}, total = 0, skip = {}, seen = {}, wait = 0, money = 0, items = 0, letters = 0, only = more and more.only, paid = more and more.paid }
	for _, letter in ipairs(list) do
		if Mail.CanTake(letter) or run.paid == letter.id then
			run.ids[letter.id] = true
			run.total = run.total + 1
		end
	end
	if run.total == 0 then
		run = nil
		return
	end
	ns:Step("Began taking")
	worker:Show()
	ns:Fire("TAKING")
end

---------------------------------------------------------------------------------------------------------------
-- Sending back and throwing away
---------------------------------------------------------------------------------------------------------------

-- True when the game would delete the letter, false when it would go back to its sender.
function Mail:IsMine(letter)
	return InboxItemCanDelete(letter.index) and true or false
end

function Mail:Return(id)
	local letter = self:Find(id)
	if letter and not self:IsMine(letter) then
		emptied = letter.index
		ReturnInboxItem(letter.index)
	end
end

function Mail:Delete(id)
	local letter = self:Find(id)
	if letter and self:IsMine(letter) then
		emptied = letter.index
		ns:Step("Deleted a letter")
		DeleteInboxItem(letter.index)
	end
end

-- Clearing. The game takes an emptied letter without words away by itself, but not one that was opened before. Only letters
-- that we emptied during this visit are looked at. Right before deleting, the letter is read afresh: nothing may be in it, no
-- price, no words after asking as often as we do, and the game has to say that it would be deleted, not sent back.
-- A forwarded letter goes too once the new one is sent, if all its words went along.
local sweepWait = 0

function Mail:PassedOn(id, words)
	passedOn[id], emptiedByUs[id] = words, GetTime() + 10
	sweeper:Show()
end

sweeper:SetScript("OnUpdate", function(self, elapsed)
	sweepWait = sweepWait - elapsed
	if sweepWait > 0 then
		return
	end
	sweepWait = 0.5
	if not next(emptiedByUs) then
		self:Hide()
		return
	elseif run or back or Pending() then
		return
	end
	stale = true
	for id, till in pairs(emptiedByUs) do
		local letter = Mail:Find(id)
		if not letter or GetTime() > till or not ns.db.clearEmpty or Mail.IsFull(letter) or letter.cod > 0 or letter.gm or not letter.read then
			emptiedByUs[id] = nil
		elseif Mail:Body(letter) ~= "" and Mail:Body(letter) ~= passedOn[id] then
			emptiedByUs[id] = nil
		elseif (passedOn[id] or Mail:Asked(letter)) and Mail:IsMine(letter) then
			emptiedByUs[id], passedOn[id] = nil, nil
			Mail:Delete(id)
			return -- one at a time
		end
	end
end)

-- Sends many back, or deletes many empty ones, one after another. Those the game would delete instead of returning are left
-- alone, and a letter is only deleted when a fresh look shows that nothing is in it.
local Returner = {}
ns.Returner = Returner

local returning = CreateFrame("Frame")
returning:Hide()

function Returner:IsRunning()
	return back ~= nil
end

function Returner:Progress()
	return back and back.done or 0, back and back.total or 0
end

function Returner:Stop(why)
	if back then
		local done, total, deletes = back.done, back.total, back.deletes
		back = nil
		returning:Hide()
		ns:Print(("%s %d of %d %s.%s"):format(deletes and "deleted" or "returned", done, total, total == 1 and "letter" or "letters", why and " " .. why or ""))
		ns:Fire("TAKING")
	end
end

function Returner:Word()
	return back and back.deletes and "Deleting" or "Returning"
end

-- An opened letter with nothing in it that the game would delete.
function Mail:IsEmpty(letter)
	return letter.read and not self.IsFull(letter) and letter.cod == 0 and not letter.gm and self:IsMine(letter)
end

function Returner:Start(list, deletes)
	if back or run then
		return
	end
	local ids = {}
	for _, letter in ipairs(list) do
		if deletes and Mail:IsEmpty(letter) or not deletes and not Mail:IsMine(letter) then
			ids[#ids + 1] = letter.id
		end
	end
	if ids[1] then
		back = { ids = ids, total = #ids, done = 0, wait = 0, deletes = deletes }
		returning:Show()
		ns:Fire("TAKING")
	end
end

returning:SetScript("OnUpdate", function(_, elapsed)
	back.wait = back.wait - elapsed
	if back.wait > 0 then
		return
	end
	back.wait = PAUSE
	if back.await then
		if not Mail:Find(back.await) then
			back.done, back.await = back.done + 1, nil
			ns:Fire("TAKING")
		elseif GetTime() - back.at > PATIENCE then -- the game won't have it: go on with the next
			back.await, emptied = nil, nil
		else
			return
		end
	end
	if MustWait(back) then
		return
	end
	local busy, who = ns.MailPartners:Busy()
	if busy then
		Returner:Stop((who or "Something else") .. " is emptying the mailbox now, so this stopped.")
		return
	end
	local id = table.remove(back.ids)
	if not id then
		Returner:Stop()
	elseif not back.deletes and Mail:Find(id) then
		back.await, back.at = id, GetTime()
		Mail:Return(id)
	elseif back.deletes then
		stale = true
		local letter = Mail:Find(id)
		if letter and Mail:IsEmpty(letter) then
			back.await, back.at = id, GetTime()
			Mail:Delete(id)
		end
	end
end)

-- Many reports can come at once, from us or because of other addons. The window hears of the first right away and of the
-- rest together, so a flood of them can't keep it drawing.
local QUIET = 0.1
local toldAt, telling = -QUIET, nil -- telling: the wait that is running

local function Tell()
	if telling then
		return
	elseif GetTime() - toldAt >= QUIET then
		toldAt = GetTime()
		ns:Fire("LETTERS_CHANGED")
	else
		local mine = {}
		telling = mine
		C_Timer.After(QUIET, function()
			if telling == mine then
				telling, toldAt = nil, GetTime()
				ns:Fire("LETTERS_CHANGED")
			end
		end)
	end
end

-- The mailbox shows only so many letters at a time. Once some of them left, ask for those that wait. The game answers such
-- a question about once a minute.
local ASK_AGAIN = 60
local rest = CreateFrame("Frame")
local most, restWait = 0, 0
rest:Hide()
rest:SetScript("OnUpdate", function(_, elapsed)
	restWait = restWait - elapsed
	if restWait > 0 then
		return
	end
	restWait = 1
	local shown = GetInboxNumItems()
	most = math.max(most, shown)
	if Mail:Hidden() == 0 or shown >= most or run or back or Pending() or not CheckInbox then
		return
	elseif C_Mail.CanCheckInbox then
		if not C_Mail.CanCheckInbox() then
			return
		end
		restWait = 5
	else
		restWait = ASK_AGAIN
	end
	most = 0
	ns:Step("Asked for the letters that wait")
	CheckInbox()
end)
ns:On("WINDOW_SHOWN", function()
	most, restWait = 0, C_Mail.CanCheckInbox and 1 or ASK_AGAIN -- the game asked by itself just now
	rest:Show()
end)
ns:On("WINDOW_HIDDEN", function() rest:Hide() end)

local events = CreateFrame("Frame")
events:RegisterEvent("MAIL_INBOX_UPDATE")
events:RegisterEvent("MAIL_FAILED")
events:RegisterEvent("SECURE_TRANSFER_CONFIRM_TAKE_MAIL_MONEY")
events:SetScript("OnEvent", function(_, event)
	if event == "MAIL_INBOX_UPDATE" then
		stale = true
		ns:Step("Heard of a change in the mailbox")
		Tell()
	elseif event == "MAIL_FAILED" then
		emptied = nil
		if run and run.await then
			run.await.at = 0 -- don't wait for it any longer
		elseif back then
			back.at = 0
		end
	elseif run then -- the game asks about money from strangers itself, and doesn't say what you answered
		Finish("the game wants to know if you trust this sender. Take the rest after that.")
	end
end)

ns:On("WINDOW_HIDDEN", function()
	stale = true -- the next visit begins with a fresh look
	Taker:Stop()
	Returner:Stop()
	bodies, emptiedByUs, passedOn = {}, {}, {}
	toldAt, telling = -QUIET, nil -- the next visit starts fresh
end)
