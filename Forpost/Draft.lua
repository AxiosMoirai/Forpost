-- The letter you are writing. What is attached is always read from the game's own letter, so items that come from another
-- addon's bags show up as well. A letter holds twelve; what doesn't fit waits here and goes in letters of its own.
--
-- SendMail is called as a global: other addons put a question of theirs in its place. Questions, theirs or the game's own
-- about strangers, can be cancelled without any event. So nothing waits for an answer, and the letter stays as it is
-- until the game says that it went out.
local ADDON, ns = ...

local Items, Layout = ns.Items, ns.Layout

local Draft = { to = "", subject = "", body = "", money = 0, cod = false, queue = {} }
ns.Draft = Draft

local SLOTS = ATTACHMENTS_MAX_SEND or 12
Draft.SLOTS = SLOTS
local SETTLE = 0.4 -- seconds between two letters
local AGAIN = 1.5 -- a second press this soon after the first is a slip

local sent -- what went to the game and when, until it is confirmed
local series -- more letters follow by themselves: { letters, items }

-- { slot, name, itemID, icon, count, quality, link } for everything on the letter.
function Draft:Attached()
	local list = {}
	for slot = 1, SLOTS do
		if HasSendMailItem(slot) then
			local name, itemID, icon, count, quality = GetSendMailItem(slot)
			list[#list + 1] = { source = "draft", key = "draft:" .. slot, letterSlot = slot, name = name or "...", itemID = itemID, icon = icon,
				count = count or 1, quality = quality, link = GetSendMailItemLink and GetSendMailItemLink(slot) or nil }
		end
	end
	return list
end

-- Marks the bag items that are on the letter (item.letterSlot) or wait for the next one (item.queued). The game only says
-- which bag places are taken, so an item is matched with a place that holds the same.
function Draft:Mark(bags)
	local left = self:Attached()
	for _, item in ipairs(bags) do
		item.letterSlot, item.queued = nil, self.queue[item.key] == item.itemID or nil
		if item.locked then
			for i, on in ipairs(left) do
				if on.itemID == item.itemID and on.count == item.count then
					item.letterSlot = on.letterSlot
					table.remove(left, i)
					break
				end
			end
		end
	end
	return bags
end

local function FreeSlot()
	for slot = 1, SLOTS do
		if not HasSendMailItem(slot) then
			return slot
		end
	end
end

function Draft:Queued()
	local count = 0
	for _ in pairs(self.queue) do
		count = count + 1
	end
	return count
end

-- Puts an item from the bags on the letter. Returns false if it can't be mailed.
local function Attach(item, slot)
	ClearCursor()
	C_Container.PickupContainerItem(item.bag, item.slot)
	ClickSendMailItemButton(slot)
	if HasSendMailItem(slot) then
		return true
	end
	ClearCursor()
	return false
end

-- A on a bag item: on the letter, off it again, or in line for the next letter when this one is full.
function Draft:Toggle(item)
	if item.letterSlot then
		ClickSendMailItemButton(item.letterSlot, true)
	elseif item.queued then
		self.queue[item.key] = nil
	elseif item.locked then
		return
	else
		self:Add(item)
	end
	ns:Fire("DRAFT_CHANGED")
end

-- Only a part of a stack. Returns false if that didn't work.
function Draft:AddPart(item, count)
	local slot = FreeSlot()
	if not slot then
		return false
	end
	ClearCursor()
	C_Container.SplitContainerItem(item.bag, item.slot, count)
	ClickSendMailItemButton(slot)
	if HasSendMailItem(slot) then
		return true
	end
	ClearCursor()
	return false
end

-- So many of an item, from these stacks in this order: whole ones first, then a part of one. short: only what fits on this
-- letter, nothing in line for the next. Returns how many are missing.
function Draft:AddAmount(stacks, count, short)
	local used = {}
	for _, item in ipairs(stacks) do
		if count > 0 and item.count <= count and (not short or FreeSlot()) and self:Add(item) then
			count, used[item] = count - item.count, true
		end
	end
	for _, item in ipairs(stacks) do
		if count > 0 and not used[item] and item.count > count and self:AddPart(item, count) then
			count = 0
		end
	end
	return count
end

function Draft:Add(item)
	local slot = FreeSlot()
	if slot then
		if not Attach(item, slot) then
			UIErrorsFrame:AddMessage(item.name .. " can't be mailed.", 1, 0.1, 0.1)
			return false
		end
	elseif self.cod and self.money > 0 then
		UIErrorsFrame:AddMessage("A letter with a price holds 12 items.", 1, 0.1, 0.1)
		return false
	else
		self.queue[item.key] = item.itemID
	end
	return true
end

-- Every stack of the same item, or none of them when all are on already.
function Draft:ToggleAll(item, bags)
	local same = {}
	for _, other in ipairs(bags) do
		if other.itemID == item.itemID then
			same[#same + 1] = other
		end
	end
	self:ToggleMany(same)
end

-- How many of them are on the letter or wait for the next one.
function Draft:CountOn(items)
	local on = 0
	for _, item in ipairs(items) do
		on = on + ((item.letterSlot or item.queued) and 1 or 0)
	end
	return on
end

function Draft:ToggleMany(same)
	local on = self:CountOn(same)
	for _, other in ipairs(same) do
		local has = other.letterSlot or other.queued
		if on == #same then
			self:Toggle(other)
		elseif not has and not other.locked and not self:Add(other) then
			break
		end
	end
	ns:Fire("DRAFT_CHANGED")
end

-- What to call a letter without a subject.
function Draft:Title()
	if strtrim(self.subject) ~= "" then
		return self.subject
	end
	local first = self:Attached()[1]
	if first then
		return first.name .. (first.count > 1 and " (" .. first.count .. ")" or "")
	end
	return self.money > 0 and "Money" or strtrim(self.body) ~= "" and "Letter" or ""
end

function Draft:Postage()
	return GetSendMailPrice() or 0
end

-- True while the game has payment on delivery turned off for everyone.
function Draft:NoPayments()
	return not C_Mail.IsCODEnabled()
end

-- Why you can't ask to be paid for what is on the letter, or nil. The game itself can have payment on delivery turned off.
function Draft:WhyNoPay()
	if self:NoPayments() then
		return COD_DISABLED or "The game has payment on delivery turned off right now."
	elseif not self:Attached()[1] then
		return "Put an item on the letter first, then you can ask to be paid for it."
	end
end

function Draft:CanPay()
	return self:WhyNoPay() == nil
end

-- Why it can't go yet, or nil.
function Draft:Problem()
	if strtrim(self.to) == "" then
		return "Choose who it is for."
	elseif self:Title() == "" then
		return "Add an item, money or a few words."
	elseif self.cod and self.money > 0 and not self:Attached()[1] then
		return "Only items can have a price."
	elseif self:Postage() + (self.cod and 0 or self.money) > GetMoney() then
		return "You don't have enough money."
	end
end

local function Post(draft)
	local attached = draft:Attached()
	local cod = draft.cod and draft.money > 0 and attached[1] ~= nil
	sent = {
		at = GetTime(), to = strtrim(draft.to), subject = draft:Title(), money = cod and 0 or draft.money, cod = cod and draft.money or 0, items = attached,
		body = draft.body, forwards = draft.forwards,
	}
	SetSendMailCOD(0)
	SetSendMailMoney(0)
	if cod then
		SetSendMailCOD(draft.money)
	elseif draft.money > 0 then
		SetSendMailMoney(draft.money)
	end
	SendMail(sent.to, sent.subject, draft.body)
end

local function Important(draft)
	if draft.money > 0 or not ns.People:Knows(draft.to) then
		return true
	end
	for _, item in ipairs(draft:Attached()) do
		if item.quality and item.quality >= 3 then
			return true
		end
	end
	return false
end

function Draft:Letters()
	return 1 + math.ceil(self:Queued() / SLOTS)
end

function Draft:Send()
	if sent and GetTime() - sent.at < AGAIN or series and not sent then
		return
	end
	local problem = self:Problem()
	if problem then
		UIErrorsFrame:AddMessage(problem, 1, 0.1, 0.1)
		return
	end
	local function Go()
		series = self:Queued() > 0 and { letters = 0, items = 0 } or nil
		Post(self)
	end
	if ns.db.ask == "never" or ns.db.ask == "important" and not Important(self) then
		Go()
		return
	end
	local count, what = #self:Attached() + self:Queued(), {}
	if count > 0 then
		what[1] = count == 1 and "1 item" or count .. " items"
	end
	if self.money > 0 then
		what[#what + 1] = (self.cod and "to be paid with " or "") .. ns.UI.Money(self.money)
	end
	local text = table.concat(what, self.cod and ", " or " and ")
	if self:Letters() > 1 then
		text = text .. "\nThat takes " .. self:Letters() .. " letters."
	end
	if not ns.People:Knows(self.to) then
		text = text .. "\nThis name isn't on any of your lists."
	end
	ns.Confirm:Ask({ title = "Send to " .. strtrim(self.to) .. "?", text = strtrim(text), { "A", "Send", Go } })
end

-- The items that waited go on the next letter.
local function NextLetter()
	if not series or not ns.window:IsShown() then
		series = nil
		return
	end
	local put, failed = 0, {}
	for _, item in ipairs(Layout.Sort(Items.Bags(), "bags")) do
		if Draft.queue[item.key] == item.itemID and put < SLOTS then
			local slot = FreeSlot()
			if slot and Attach(item, slot) then
				put = put + 1
			else
				failed[#failed + 1] = item.name
			end
			Draft.queue[item.key] = nil
		end
	end
	if failed[1] then
		ns:Print("couldn't mail " .. table.concat(failed, ", ") .. ".")
	end
	if put == 0 then
		Draft.queue = {}
		ns:Print(("sent %d items in %d letters."):format(series.items, series.letters))
		series = nil
	elseif Draft:Problem() then
		ns:Print("stopped: " .. Draft:Problem())
		series = nil
	else
		Post(Draft)
	end
	ns:Fire("DRAFT_CHANGED")
end

function Draft:IsSending()
	return series ~= nil
end

function Draft:Clear()
	self.subject, self.body, self.money, self.cod, self.forwards = "", "", 0, false, nil
	ns:Fire("DRAFT_CHANGED")
end

-- An empty letter to someone, as an answer.
function Draft:Reply(letter)
	self.to, self.body, self.forwards = letter.sender, "", nil
	local prefix = MAIL_REPLY_PREFIX or "RE:"
	self.subject = letter.subject:sub(1, #prefix) == prefix and letter.subject or prefix .. " " .. letter.subject
	ns:Fire("DRAFT_CHANGED")
end

local events = CreateFrame("Frame")
events:RegisterEvent("MAIL_SEND_INFO_UPDATE")
events:RegisterEvent("MAIL_SEND_SUCCESS")
events:RegisterEvent("MAIL_FAILED")
events:SetScript("OnEvent", function(_, event)
	if event == "MAIL_SEND_INFO_UPDATE" then
		ns:Fire("DRAFT_CHANGED", true)
	elseif event == "MAIL_SEND_SUCCESS" and sent then
		local letter = sent
		sent = nil
		ns.People:Wrote(letter.to)
		ns:Fire("SENT", letter)
		if series then
			series.letters, series.items = series.letters + 1, series.items + #letter.items
			Draft.money, Draft.forwards = 0, nil
			C_Timer.After(SETTLE, NextLetter)
		else
			ns:Print("your letter to " .. letter.to .. " is on its way.")
			Draft:Clear() -- the name stays, for the next one
		end
	elseif event == "MAIL_FAILED" and sent then
		sent, series = nil, nil
		ns:Fire("DRAFT_CHANGED")
	end
end)

ns:On("WINDOW_HIDDEN", function()
	Draft.queue, sent, series = {}, nil, nil
	Draft.to = ""
	Draft:Clear()
end)
