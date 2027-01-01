-- The Send tab: who, what, how much and a few words, each a row of the column. The panel shows the letter as it will go.
-- With a controller, text is typed on our own on-screen keyboard: see Keyboard.lua.
local ADDON, ns = ...

local UI, Theme, Kit, Items, Layout, Draft, Panel = ns.UI, ns.Theme, ns.Kit, ns.Items, ns.Layout, ns.Draft, ns.Panel

local Send = { key = "send", name = "Send", order = 20, steps = "Step" }
ns.Send = Send

local bags = {}

local STEPS = {
	{ key = "to", name = "To", icon = "Interface\\Icons\\INV_Letter_15" },
	{ key = "items", name = "Items", icon = "Interface\\Icons\\INV_Misc_Bag_08" },
	{ key = "types", name = "By type", icon = "Interface\\Icons\\INV_Misc_Bag_10" },
	{ key = "money", name = "Money", icon = "Interface\\Icons\\INV_Misc_Coin_01" },
	{ key = "text", name = "Message", icon = "Interface\\Icons\\INV_Misc_Note_01" },
}

local TextBox = Kit.TextBox

---------------------------------------------------------------------------------------------------------------
-- To
---------------------------------------------------------------------------------------------------------------

local toPage

local function Next()
	ns.window:SetCategory("items", true)
end

local function PickName(who)
	if who.blocked then
		return
	end
	Draft.to = who.name
	toPage.typed = nil
	ns:Fire("DRAFT_CHANGED")
	Next()
end

local function BuildTo()
	toPage = CreateFrame("Frame", nil, ns.window)
	toPage:SetSize(536, 436)
	local page = toPage
	page.box = TextBox(page, 40, 77, false, function()
		if strtrim(Draft.to) ~= "" then
			Next()
		end
	end, function(text)
		Draft.to, page.typed = text, text
		page:Refresh()
		ns.window:DrawSide()
		ns.window:Describe()
	end)
	page.box:SetPoint("TOPLEFT")
	page.box:SetPoint("TOPRIGHT")
	page.box.hint:SetText("Type a name, or choose one below")
	-- The names stay above the keyboard, fewer at a time.
	local function Room(typing)
		page.list:SetHeight(384 - (typing and ns.Keyboard.HEIGHT + 4 or 0))
		page:Refresh()
	end
	function page:Write()
		local opened = ns.Keyboard:Open({ box = self.box, most = 77, names = true, page = self,
			done = function()
				if strtrim(Draft.to) ~= "" then
					Next()
				end
			end,
			up = function()
				if self.flow.focus then
					self.flow:Focus(self.flow.focus)
				end
			end,
			close = function() Room(false) end,
		})
		if opened then
			Room(true)
		else
			self.box.edit:SetFocus()
		end
	end
	page.list = CreateFrame("Frame", nil, page)
	page.list:SetPoint("TOPLEFT", 0, -52)
	page.list:SetSize(536, 384)
	page.flow = Kit.Flow(page.list, {
		look = function(who)
			local color = Theme.ClassColor(who.class)
			if who.blocked then
				return { name = who.name, color = "dim", value = who.blocked.short, valueColor = "dim", dim = true }
			end
			return { name = who.name, color = color or "text", value = who.note == "Offline" and who.met and "Off" or who.note == "Online" and who.met and "On" or who.level and who.level > 0 and who.level or who.note == "Online" and "On" or "", valueColor = "dim",
				tick = strlower(who.name) == strlower(Draft.to) }
		end,
		focus = function(who)
			page.at = "list"
			page.box.ring:Hide()
			page:Tell(who)
			ns.window:Describe()
		end,
		activate = PickName,
	})
	page.at = "list"
	-- Where the focused name comes from, when it isn't one of our own lists, or how you met.
	function page:Tell(who)
		self.from:SetText(who and (who.met or who.from and "Name from " .. who.from) or "")
	end
	page.from = UI.Text(page.box, 14, "dim")
	page.from:SetPoint("RIGHT", page.box, "RIGHT", -12, 0)

	function page:Refresh()
		self.box:Set(Draft.to)
		self.flow:Set(ns.People:Groups(self.typed), "names", self.typed and "Nobody on your lists starts with that. You can still send to this name."
			or "Your characters show up here once each has logged in with this addon.")
	end

	function page:Focus(on)
		self:Refresh()
		if self.at == "list" and not self.flow.focus then
			self.at = "box"
		end
		self.flow:SetActive(on and self.at == "list")
		self:Tell(self.flow:Item())
		self.box.ring:SetShown(on and self.at == "box" or false)
		if not on then
			self.box.edit:ClearFocus()
		end
	end

	function page:Typing()
		return self.box.edit:HasFocus()
	end

	function page:OnButton(key, isRepeat)
		local typing = self.box.edit:HasFocus()
		if typing and (key == "A" or key == "B" or key == "DOWN") then
			self.box.edit:ClearFocus()
			if key == "A" and strtrim(Draft.to) ~= "" then
				Next()
			elseif key == "DOWN" and self.flow.focus then
				self.flow:Focus(self.flow.focus)
			end
			return true
		elseif self.at == "box" then
			if key == "A" then
				self:Write()
				return true
			elseif key == "DOWN" and self.flow.focus then
				self.flow:Focus(self.flow.focus)
				return true
			end
			if key == "Y" and not isRepeat and strtrim(Draft.to) ~= "" then
				self:Pin({ name = Draft.to })
				return true
			elseif key == "RS" and not isRepeat and strtrim(Draft.to) ~= "" then
				self:Note(strtrim(Draft.to))
				return true
			end
			return key == "UP" or key == "RIGHT"
		elseif key == "UP" and self.flow.focus and self.flow.focus.page == 1 and self.flow.focus.line == 1 then
			self.at = "box"
			self:Focus(true)
			ns.Hints:Refresh()
			return true
		elseif key == "UP" or key == "DOWN" or key == "LEFT" or key == "RIGHT" then
			return self.flow:Move(key) ~= "side"
		elseif key == "A" and self.flow:Item() then
			PickName(self.flow:Item())
			return true
		elseif (key == "Y" or key == "RS") and self.flow:Item() and self.flow:Item().blocked then
			return true -- a pin or a note would put them among those you can write to
		elseif key == "Y" and not isRepeat and self.flow:Item() then
			self:Pin(self.flow:Item())
			return true
		elseif key == "RS" and not isRepeat and self.flow:Item() then
			self:Note(self.flow:Item().name)
			return true
		end
	end

	function page:Note(name)
		ns.Question:Ask({ tab = "send", row = "to", label = "NOTE ON " .. name:upper(), hint = "For example: Makes bags, wants the cloth", most = 80, text = ns.People:Note(name) or "",
			what = function() return "Only you see it. It shows here and at letters from " .. name .. ". Saving it empty removes it." end,
			save = function(text)
				ns.People:SetNote(name, text)
				return true
			end,
			other = ns.People:Forget(name, true) and { "Remove from lists", function()
				ns.Confirm:Ask({ title = "Remove " .. name .. "?", text = "The name leaves your lists. It comes back when you write to them, meet them or log in with them again.",
					{ "A", "Remove", function()
						ns.People:Forget(name)
						ns.window:Refresh()
					end } })
			end } or nil })
	end

	function page:Pin(who)
		ns.People:TogglePin(who)
		self:Refresh()
		ns.Hints:Refresh()
	end

	function page:Hints()
		if self.box.edit:HasFocus() then
			return { { "A", "Done" } }
		elseif self.at == "list" and self.flow:Item() and self.flow:Item().blocked then
			return { { "X", "Send" } }
		end
		local list = { { "A", self.at == "box" and "Type" or "Choose", click = "LEFT" }, { "X", "Send" } }
		local name = self.at == "box" and strtrim(Draft.to) or self.at == "list" and self.flow:Item() and self.flow:Item().name
		if name and name ~= "" then
			list[3] = { "Y", ns.People:Pinned(name) and "Unpin" or "Pin" }
			list[4] = { "RS", ns.People:Note(name) and "Change note" or "Note" }
		end
		return list
	end
end

---------------------------------------------------------------------------------------------------------------
-- Money
---------------------------------------------------------------------------------------------------------------

-- Each digit has its own place: up and down change it, left and right go to the next.
local PLACES = { 10000000, 1000000, 100000, 10000, 1000, 100, 10, 1 }
local moneyPage

local function MostMoney()
	return Draft.cod and 99999999 or math.max(0, math.min(99999999, GetMoney() - Draft:Postage()))
end

local function SetMoney(copper)
	Draft.money = math.max(0, math.min(MostMoney(), copper))
	ns:Fire("DRAFT_CHANGED")
	moneyPage:Refresh()
	ns.window:DrawSide()
	ns.window:Describe()
end

local function BuildMoney()
	moneyPage = CreateFrame("Frame", nil, ns.window)
	moneyPage:SetSize(536, 436)
	local page = moneyPage
	local card = UI.Card(page, "panel", "border")
	card:SetPoint("TOPLEFT", 4, -4)
	card:SetPoint("BOTTOMRIGHT", -4, 4)
	page.digits, page.at = {}, 4
	local x = 30
	for i, worth in ipairs(PLACES) do
		local digit = UI.Panel(card, "bg", "border", "Button")
		digit:SetSize(46, 64)
		digit:SetPoint("TOPLEFT", x, -190)
		digit.text = UI.Text(digit, 32, "text")
		digit.text:SetPoint("CENTER")
		digit.up, digit.down = UI.Text(card, 18, "accent"), UI.Text(card, 18, "accent")
		digit.up:SetText("+")
		digit.down:SetText("-")
		digit.up:SetPoint("BOTTOM", digit, "TOP", 0, 6)
		digit.down:SetPoint("TOP", digit, "BOTTOM", 0, -6)
		digit.ring = Kit.Ring(digit, 3, 3)
		digit:SetScript("OnClick", function() page.at = i; SetMoney(Draft.money + worth) end)
		digit:EnableMouseWheel(true)
		digit:SetScript("OnMouseWheel", function(_, delta) page.at = i; SetMoney(Draft.money + worth * delta) end)
		page.digits[i] = digit
		x = x + 50
		if i == 4 or i == 6 or i == 8 then
			local coin = card:CreateTexture(nil, "ARTWORK")
			coin:SetSize(18, 18)
			coin:SetPoint("LEFT", digit, "RIGHT", 4, 0)
			coin:SetTexture("Interface\\MoneyFrame\\UI-" .. (i == 4 and "Gold" or i == 6 and "Silver" or "Copper") .. "Icon")
			x = x + 28
		end
	end
	-- Two answers side by side, the chosen one lit; the button between them switches.
	page.ways = {}
	for i, name in ipairs({ "Send money", "Ask for payment" }) do
		local way = UI.Panel(card, "bg", "border", "Button")
		way:SetSize(200, 52)
		way:SetPoint("TOP", i == 1 and -124 or 124, -46)
		way.glow = way:CreateTexture(nil, "ARTWORK")
		way.glow:SetPoint("TOPLEFT", 2, -2)
		way.glow:SetPoint("BOTTOMRIGHT", -2, 2)
		Theme:Paint(way.glow, function(region)
			local r, g, b = Theme:Get("accent")
			region:SetColorTexture(r, g, b, 0.22)
		end)
		way.text = UI.Text(way, 18, "text")
		way.text:SetPoint("CENTER")
		way.text:SetText(name)
		way:SetScript("OnClick", function()
			if Draft.cod ~= (i == 2) then
				page:OnButton("A")
			end
		end)
		page.ways[i] = way
	end
	page.switch = UI.Glyph(card, 28, "A")
	page.switch:SetPoint("TOP", 0, -58)
	page.note = UI.Text(card, 15, "dim")
	page.note:SetPoint("TOP", 0, -300)
	page.note:SetWidth(440)

	function page:Refresh()
		local off = Draft:NoPayments()
		local no = not Draft.cod and (off or self.asked) and Draft:WhyNoPay()
		if not no then
			self.asked = nil
		end
		for i, way in ipairs(self.ways) do
			local chosen = Draft.cod == (i == 2)
			way.glow:SetShown(chosen)
			way:SetAlpha(off and i == 2 and 0.45 or 1)
			way.text:SetThemeColor(chosen and "accent" or i == 2 and Draft:WhyNoPay() and "dim" or "text")
		end
		local begun = false
		for i, digit in ipairs(self.digits) do
			local value = math.floor(Draft.money / PLACES[i]) % 10
			begun = begun or value > 0 or i >= 8
			digit.text:SetText(value)
			digit.text:SetThemeColor(begun and "text" or "dim")
			local here = self.on and i == self.at
			digit.ring:SetShown(here or false)
			digit.up:SetShown(here or false)
			digit.down:SetShown(here or false)
		end
		self.note:SetText(no or Draft.cod and "Set the price. They only get the items after paying it, and unpaid letters come back to you."
			or "This much goes along with the letter.")
		self.note:SetThemeColor(no and not off and "bad" or "dim")
		self.switch:SetShown(Draft.cod or not off)
	end

	function page:Focus(on)
		self.on = on
		self:Refresh()
	end

	function page:OnButton(key, isRepeat)
		if key == "UP" or key == "DOWN" then
			local worth = PLACES[self.at]
			local value = math.floor(Draft.money / worth) % 10
			if key == "UP" then
				SetMoney(Draft.money + (value == 9 and -9 or 1) * worth) -- a digit goes round by itself
			else
				SetMoney(Draft.money + (value == 0 and Draft.money + 9 * worth <= MostMoney() and 9 or value == 0 and 0 or -1) * worth)
			end
		elseif key == "LEFT" and self.at == 1 then
			return false
		elseif key == "LEFT" or key == "RIGHT" then
			self.at = math.max(1, math.min(#PLACES, self.at + (key == "LEFT" and -1 or 1)))
			self:Refresh()
		elseif key == "A" and not isRepeat then
			if Draft:NoPayments() and not Draft.cod then
				return true -- nothing to switch to
			elseif Draft.cod or Draft:CanPay() then
				Draft.cod = not Draft.cod
				SetMoney(Draft.money)
			else
				self.asked = true -- the note says why not
				self:Refresh()
			end
		elseif key == "Y" and not isRepeat then
			SetMoney(0)
		else
			return false
		end
		return true
	end

	function page:Hints()
		local list = { { "UP", "" }, { "DOWN", "Change" } }
		if Draft.cod or not Draft:NoPayments() then
			list[3] = { "A", Draft.cod and "Send money" or "Ask for payment" }
		end
		list[#list + 1] = { "X", "Send" }
		if Draft.money > 0 then
			list[#list + 1] = { "Y", "Clear" }
		end
		return list
	end
end

---------------------------------------------------------------------------------------------------------------
-- Message
---------------------------------------------------------------------------------------------------------------

local textPage

local function BuildText()
	textPage = CreateFrame("Frame", nil, ns.window)
	textPage:SetSize(536, 436)
	local page = textPage
	page.at = 1
	page.boxes = {
		TextBox(page, 40, 64, false, function() page.boxes[2].edit:SetFocus() end, function(text)
			Draft.subject = text
			ns.window:Describe()
		end),
		TextBox(page, 300, 500, true, nil, function(text)
			Draft.body = text
			ns.window:DrawSide()
		end),
	}
	page.labels = {}
	for i, name in ipairs({ "SUBJECT", "MESSAGE" }) do
		local label = UI.Text(page, 15, "accent")
		label:SetPoint("TOPLEFT", 4, i == 1 and -2 or -78)
		page.labels[i] = label
		label:SetText(name)
		page.boxes[i]:SetPoint("TOPLEFT", 0, i == 1 and -24 or -100)
		page.boxes[i]:SetPoint("TOPRIGHT", 0, i == 1 and -24 or -100)
	end
	-- The keyboard covers the lower half, so the box that is written in goes to the top.
	local function Arrange(typing)
		for i, box in ipairs(page.boxes) do
			local top = (i == 1 or typing == 2) and -24 or -100
			local shown = typing ~= 2 or i == 2
			box:SetShown(shown)
			page.labels[i]:SetShown(shown)
			page.labels[i]:SetPoint("TOPLEFT", 4, top + 22)
			box:SetPoint("TOPLEFT", 0, top)
			box:SetPoint("TOPRIGHT", 0, top)
		end
		page.boxes[2]:SetHeight(typing == 2 and 190 or typing == 1 and 116 or 300)
	end
	function page:Write()
		local at = self.at
		local opened = ns.Keyboard:Open({ box = self.boxes[at], most = at == 1 and 64 or 500, lines = at == 2, page = self,
			close = function()
				Arrange()
				self:Refresh()
			end,
		})
		if opened then
			Arrange(at)
		else
			self.boxes[at].edit:SetFocus()
		end
	end
	page.boxes[2]:SetClipsChildren(true)
	page.boxes[2].hint:SetText("Not needed. Write something if you like.")

	function page:Refresh()
		self.boxes[1].hint:SetText(Draft.subject == "" and Draft:Title() ~= "" and Draft:Title() or "The first item or the money, if you leave it empty")
		self.boxes[1]:Set(Draft.subject)
		self.boxes[2]:Set(Draft.body)
		for i, box in ipairs(self.boxes) do
			box.ring:SetShown(self.on and i == self.at or false)
		end
	end

	function page:Focus(on)
		self.on = on
		self:Refresh()
		if not on then
			self.boxes[1].edit:ClearFocus()
			self.boxes[2].edit:ClearFocus()
		end
	end

	local function Typing()
		return page.boxes[1].edit:HasFocus() or page.boxes[2].edit:HasFocus()
	end

	function page:OnButton(key, isRepeat)
		if Typing() and (key == "A" or key == "B") then
			self.boxes[1].edit:ClearFocus()
			self.boxes[2].edit:ClearFocus()
		elseif key == "UP" or key == "DOWN" then
			self:Focus(false)
			self.at = key == "UP" and 1 or 2
			self:Focus(true)
		elseif key == "A" and not isRepeat then
			self:Write()
		else
			return key == "RIGHT"
		end
		ns.Hints:Refresh()
		return true
	end

	function page:Hints()
		return Typing() and { { "A", "Done" } } or { { "A", "Type" }, { "X", "Send" } }
	end
end

---------------------------------------------------------------------------------------------------------------
-- Your own sets: what is on the letter now, kept under a name to attach again. A type that was put on as a whole is kept as
-- that type, so new things of it belong to the set as well.
---------------------------------------------------------------------------------------------------------------

ns.defaults.sets = {} -- { name, types = { [key] = name }, items = { [itemID] = name } }, in the order they were made
local MOST_SETS = 8

local marking = false -- the list of what is never attached is open
local wholeTypes = {} -- [key] = true: attached as a type

local function SetStacks(set)
	local stacks, has = {}, {}
	for _, group in ipairs(Layout.Types(ns.Never:Free(bags))) do
		for _, kind in ipairs(group.items) do
			for _, item in ipairs(set.types[kind.key] and kind.stacks or {}) do
				if not has[item] then
					has[item] = true
					stacks[#stacks + 1] = item
				end
			end
		end
	end
	for _, item in ipairs(bags) do
		if set.items[item.itemID] and not has[item] and not ns.Never:Is(item.itemID) then
			stacks[#stacks + 1] = item
		end
	end
	return stacks
end

-- What is on the letter, as a set without a name. Nil when nothing is.
local function FromLetter()
	bags = Draft:Mark(Items.Bags())
	local set, covered = { types = {}, items = {} }, {}
	for _, group in ipairs(Layout.Types(ns.Never:Free(bags))) do
		for _, kind in ipairs(group.items) do
			if wholeTypes[kind.key] and Draft:CountOn(kind.stacks) == #kind.stacks then
				set.types[kind.key] = kind.name
				for _, item in ipairs(kind.stacks) do
					covered[item] = true
				end
			end
		end
	end
	for _, item in ipairs(bags) do
		if (item.letterSlot or item.queued) and not covered[item] and not ns.Never:Is(item.itemID) then
			set.items[item.itemID] = item.name
		end
	end
	return (next(set.types) or next(set.items)) and set or nil
end

local function Contents(set)
	local list = {}
	for _, name in pairs(set.types) do
		list[#list + 1] = name
	end
	table.sort(list)
	local items = {}
	for _, name in pairs(set.items) do
		items[#items + 1] = name
	end
	table.sort(items)
	for _, name in ipairs(items) do
		list[#list + 1] = name
	end
	return list
end

local function SaveSet(name)
	local set = FromLetter()
	if name == "" or not set then
		return
	end
	set.name = name
	local at = #ns.db.sets + 1
	for i, other in ipairs(ns.db.sets) do
		if strlower(other.name) == strlower(name) then
			at = i -- the same name replaces it
		end
	end
	if at > MOST_SETS then
		UIErrorsFrame:AddMessage("You can keep " .. MOST_SETS .. " sets. Delete one first.", 1, 0.1, 0.1)
		return
	end
	ns.db.sets[at] = set
	return true
end

local Marks

local function StartNaming()
	if not FromLetter() then
		UIErrorsFrame:AddMessage("Attach what belongs to the set first.", 1, 0.1, 0.1)
		return
	end
	ns.Question:Ask({ tab = "send", row = "types", label = "NAME OF THE SET", hint = "For example: For the bank", most = 24, names = true, text = "", save = SaveSet,
		what = function()
			local set = FromLetter()
			return set and "In it: " .. table.concat(Contents(set), ", ") .. "." or ""
		end })
end

-- A type or a set can remember who it goes to: attaching it then fills in the name as well.
ns.defaults.goesTo = {} -- [key of the type or set] = name

local function GoesTo(item)
	local name = ns.db.goesTo[item.key]
	return name and strlower(name) ~= strlower(ns.People:Me()) and name or nil
end

-- Where a type goes when you chose nobody: the character whose profession uses it.
local function Suggested(item)
	if not ns.db.goesTo[item.key] then
		return ns.Professions:Best(item.key)
	end
end

local function Address(item)
	local name, now = GoesTo(item), strtrim(Draft.to)
	if not name and now == "" then
		name = Suggested(item)
	end
	if not name or strlower(now) == strlower(name) then
		return
	elseif now == "" then
		Draft.to = name
	else
		ns.Confirm:Ask({ title = "Send to " .. name .. "?", text = item.name .. " goes to " .. name .. ",\nbut this letter is for " .. now .. ".", close = "Keep the name",
			{ "A", "Change the name", function()
				Draft.to = name
				ns:Fire("DRAFT_CHANGED")
			end } })
	end
end

local DeleteSet

local function AskChange(item)
	local kept, now = ns.db.goesTo[item.key], strtrim(Draft.to)
	local best, skill, rank = Suggested(item)
	local question = { title = item.name, text = kept and "Goes to " .. kept .. "." or best and "Goes to " .. best .. ", because of " .. skill .. " " .. rank .. "."
		or "Doesn't go to anyone in particular yet." }
	if now ~= "" and strlower(now) ~= strlower(kept or "") then
		question[1] = { "A", "Always to " .. now, function()
			ns.db.goesTo[item.key] = now
			ns.window:Refresh()
		end }
	elseif now == "" and not kept then
		question.text = question.text .. "\nTo set that, first choose a name under To."
	end
	if kept then
		question[#question + 1] = { "X", "To nobody", function()
			ns.db.goesTo[item.key] = nil
			ns.window:Refresh()
		end }
	end
	if item.set then
		question[#question + 1] = { "Y", "Delete set", function() DeleteSet(item.set) end }
	end
	ns.Confirm:Ask(question)
end

function DeleteSet(set)
	ns.Confirm:Ask({ title = "Delete this set?", text = set.name .. "\nThe items stay where they are.", { "A", "Delete", function()
		ns.db.goesTo["set:" .. strlower(set.name)] = nil
		for i, other in ipairs(ns.db.sets) do
			if other == set then
				table.remove(ns.db.sets, i)
				break
			end
		end
		ns.window:Refresh()
	end } })
end

---------------------------------------------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------------------------------------------

function Send:Open()
	SetSendMailShowing(true) -- now a right click in the bags, or a button of a bag addon, puts items on the letter
	wholeTypes, marking = {}, false
	if toPage then
		toPage.typed, toPage.at = nil, "list"
		toPage.flow:Rewind()
	end
	if moneyPage then
		-- From the largest coin you have some of.
		local have = GetMoney()
		moneyPage.at, moneyPage.asked = have >= 10000 and 4 or have >= 100 and 6 or 8, nil
	end
	if textPage then
		textPage.at = 1
	end
end

function Send:Close()
	SetSendMailShowing(false)
	ns.Question:Close()
	for _, page in ipairs({ toPage or false, textPage or false, moneyPage or false }) do
		if page then
			page:Focus(false)
		end
	end
end

-- Straight to the first thing that is missing.
function Send:Start(more)
	local step = more and more.reply and "text" or Draft.to == "" and "to" or "items"
	ns.window:SetCategory(step, true)
end

-- A letter to someone, from another tab.
function Send:To(name)
	Draft.to = name
	ns.window:SetTab("send")
	ns:Fire("DRAFT_CHANGED")
end

function Send:Notes(rows)
	local count = #Draft:Attached() + Draft:Queued()
	local notes = {
		to = Draft.to, items = count > 0 and count or "", money = Draft.money > 0 and UI.ShortMoney(Draft.money) or "",
		text = strtrim(Draft.body) ~= "" and "Yes" or "",
	}
	for _, row in ipairs(rows) do
		row.note = notes[row.key] or row.note
	end
end

function Send:Side()
	bags = Draft:Mark(Items.Bags())
	local list = {}
	for i, step in ipairs(STEPS) do
		list[i] = { key = step.key, name = step.name, icon = step.icon }
	end
	for _, action in ipairs(ns.MailPartners:Actions()) do
		if not action.mouse then
			list[#list + 1] = { key = action.id, name = (action.label:gsub("^Send to ", "To ")), icon = "Interface\\Icons\\INV_Letter_11", verb = "Send...",
				partner = action, action = function() Send:AskPartner(action) end }
		end
	end
	return list
end

-- A send button of another addon.
function Send:AskPartner(action)
	if action.running and action.running() then
		action.run() -- pressing it again stops it
	elseif (action.count or 1) == 0 then
		UIErrorsFrame:AddMessage("There is nothing to send.", 1, 0.1, 0.1)
	elseif action.asks then
		ns.Confirm:Ask({ title = action.label .. "?", text = ("Up to %d items go to %s.\n%s does this."):format(action.count, action.to, action.from),
			{ "A", "Send", action.run } })
	else
		action.run()
	end
end

-- What you carry, each item once, to mark what no type, set or request may take. Marked ones you don't carry come last.
function Marks()
	local groups, seen = {}, {}
	for _, group in ipairs(Layout.Group(bags)) do
		local items = {}
		for _, item in ipairs(group.items) do
			if not seen[item.itemID] then
				seen[item.itemID] = { source = "mark", key = "mark:" .. item.itemID, itemID = item.itemID, name = item.name, icon = item.icon, quality = item.quality, count = 0 }
				items[#items + 1] = seen[item.itemID]
			end
			seen[item.itemID].count = seen[item.itemID].count + item.count
		end
		if items[1] then
			groups[#groups + 1] = { key = group.key, name = group.name, items = items }
		end
	end
	local rest = {}
	for id, item in pairs(ns.db.neverItems) do
		if not seen[id] then
			rest[#rest + 1] = { source = "mark", key = "mark:" .. id, itemID = id, name = item.name, icon = item.icon, quality = item.quality }
		end
	end
	table.sort(rest, function(a, b) return a.name < b.name end)
	if rest[1] then
		groups[#groups + 1] = { key = "rest", name = "Marked, not in your bags", items = rest }
	end
	return groups
end

function Send:Back()
	if marking then
		marking = false
		ns.window:FocusOn("never")
		return true
	end
end

function Send:Leave()
	return marking and "Back" or nil
end

function Send:Fill(key, flow)
	local question = ns.Question:Page("send", key)
	if question then
		return question
	end
	if key == "to" then
		if not toPage then BuildTo() end
		return toPage
	elseif key == "money" then
		if not moneyPage then BuildMoney() end
		return moneyPage
	elseif key == "text" then
		if not textPage then BuildText() end
		return textPage
	end
	marking = marking and key == "types"
	if marking then
		flow:Set(Marks(), "list", "Nothing in your bags can be mailed.")
		return
	end
	if key == "types" then
		local groups = Layout.Types(ns.Never:Free(bags))
		for _, pick in ipairs(ns.MailPartners:Picks()) do
			local stacks = {}
			for _, item in ipairs(bags) do
				if pick.places[item.bag .. ":" .. item.slot] and not ns.Never:Is(item.itemID) then
					stacks[#stacks + 1] = item
				end
			end
			if stacks[1] then
				local last = groups[1]
				if not last or last.key ~= "picks" then
					last = { key = "picks", name = "Picked by " .. pick.from, items = {} }
					table.insert(groups, 1, last)
				end
				table.insert(last.items, { source = "type", key = "type:pick:" .. pick.key, name = pick.name, icon = pick.icon, from = pick.from, stacks = stacks })
			end
		end
		local own = { key = "sets", name = "Your sets", count = #ns.db.sets, items = {} }
		for _, set in ipairs(ns.db.sets) do
			table.insert(own.items, { source = "set", key = "set:" .. strlower(set.name), name = set.name, icon = "Interface\\Icons\\INV_Box_02", set = set, stacks = SetStacks(set) })
		end
		table.insert(groups, own.items[1] and 1 or #groups + 1, own)
		table.insert(own.items, { source = "newset", key = "newset", name = "Save as a set...", icon = "Interface\\Icons\\INV_Misc_Note_01" })
		if ns.db.neverOn then
			table.insert(own.items, { source = "never", key = "never", name = "Never attach...", icon = "Interface\\Icons\\INV_Misc_Key_03" })
		end
		flow:Set(groups, "list", "Nothing in your bags can be mailed.")
		return
	end
	flow:Set(Layout.Group(Layout.Sort(bags, "type")), ns.db.bagView, "Nothing in your bags can be mailed.")
end

function Send:Look(item)
	if item.source == "never" then
		local count = ns.Never:Count()
		return { icon = item.icon, name = item.name, left = count == 0 and "Nothing marked" or count == 1 and "1 item" or count .. " items" }
	elseif item.source == "mark" then
		local on = ns.Never:Is(item.itemID)
		return { icon = item.icon, count = item.count, quality = item.quality, name = item.name, color = item.quality and ITEM_QUALITY_COLORS[item.quality] or "text",
			left = on and "Never attached" or "", tick = on }
	elseif item.source == "newset" then
		return { icon = item.icon, name = item.name, left = "What is on the letter now" }
	elseif item.source == "type" or item.source == "set" then
		local on = Draft:CountOn(item.stacks)
		return { icon = item.icon, name = item.name, left = (#item.stacks == 1 and "1 stack" or #item.stacks .. " stacks") .. ((GoesTo(item) or Suggested(item)) and ", to " .. (GoesTo(item) or Suggested(item)) or ""), tick = on > 0 and on == #item.stacks,
			value = on > 0 and on .. " on" or "", valueColor = "good" }
	end
	local on = item.letterSlot or item.queued
	return {
		icon = item.icon, count = item.count, quality = item.quality, name = item.name, color = item.quality and ITEM_QUALITY_COLORS[item.quality],
		left = item.level and "Item level " .. item.level .. ", " .. item.kind or item.kind, tick = on and true or false,
		mark = item.letterSlot and "On" or item.queued and "Next" or ns.Never:Is(item.itemID) and "Keep" or nil, dim = item.locked and not item.letterSlot,
	}
end

function Send:About(item, row)
	if row and row.about then
		return { key = row.key, icon = row.icon, name = row.name, lines = { { row.about, nil, "text" } } }
	elseif row and row.partner then
		local action = row.partner
		return { key = row.key, icon = row.icon, name = action.label, sub = "By " .. action.from, label = "Goes to", value = action.to, note = "Up to " .. (action.count or 0) .. " items",
			lines = { { "Sends what " .. action.from .. " picked for this character. It asks before anything goes.", nil, "text" }, { "" },
				{ "You can turn this off in Options, under Other addons.", nil, "dim" } } }
	end
	if item and (item.source == "never" or item.source == "mark") then
		return { key = item.key, icon = item.icon, quality = item.quality, name = item.source == "mark" and item.name or "Never attach", lines = {
			{ "Mark what should stay in your bags. Types, your sets and requests between characters then leave it alone.", nil, "text" }, { "" },
			{ "You can still attach it yourself, under Items.", nil, "dim" } } }
	elseif item and item.source == "set" then
		local lines = { { "In this set", nil, "accent" } }
		for _, name in ipairs(Contents(item.set)) do
			lines[#lines + 1] = { name, nil, "text" }
		end
		return { key = item.key, icon = item.icon, name = item.name, sub = "Your own set", lines = lines, label = "In your bags",
			value = #item.stacks == 1 and "1 stack" or #item.stacks .. " stacks" }
	elseif item and item.source == "newset" then
		return { key = item.key, icon = item.icon, name = "Save as a set", lines = { { "Attach what you often mail together, then keep it here under a name. Next time one press attaches it all.", nil, "text" }, { "" },
			{ "A type you attached as a whole stays a type: new cloth belongs to a set with Cloth in it.", nil, "dim" } } }
	elseif item and item.from then -- a type that another addon picked
		return { key = item.key, icon = item.icon, name = item.name, sub = "By " .. item.from, lines = Panel.ItemLines(item.stacks,
			{ { #item.stacks == 1 and "1 stack" or #item.stacks .. " stacks", nil, "accent" } }) }
	end
	local attached, queued = Draft:Attached(), Draft:Queued()
	local lines = {}
	local who = toPage and toPage:IsVisible() and toPage.flow:Item()
	if who and who.blocked then
		return { key = who.key, icon = "Interface\\Icons\\INV_Letter_15", name = who.name, sub = who.met, lines = { { who.blocked.why, nil, "text" }, who.owner and { "" } or nil, who.owner and { "Played by " .. who.owner, nil, "accent" } or nil } }
	end
	if who and who.owner then
		lines = { { who.name, nil, "text" }, { "Played by " .. who.owner, nil, "accent" }, { "" } }
	end
	who = who and who.name or strtrim(Draft.to)
	if ns.People:Note(who) then
		for _, line in ipairs({ { "Your note on " .. who, nil, "accent" }, { ns.People:Note(who), nil, "text" }, { "" } }) do
			lines[#lines + 1] = line
		end
	end
	if attached[1] then
		lines[#lines + 1] = { ("Attached, %d of %d"):format(#attached, Draft.SLOTS), nil, "accent" }
		if queued > 0 then
			local more = Draft:Letters() - 1
			lines[#lines + 1] = { ("%d more in %d more %s"):format(queued, more, more == 1 and "letter" or "letters"), nil, "good" }
		end
		Panel.ItemLines(attached, lines)
	else
		lines[#lines + 1] = { "Nothing attached yet.", nil, "dim" }
	end
	local problem = Draft:Problem()
	return {
		key = "draft", icon = attached[1] and attached[1].icon or Draft.money > 0 and ns.Mail.CoinIcon(Draft.money) or "Interface\\Icons\\INV_Letter_15",
		quality = attached[1] and attached[1].quality, name = strtrim(Draft.to) ~= "" and Draft.to or "New letter", sub = Draft:Title(), lines = lines,
		status = Draft:IsSending() and "Sending..." or problem or "Ready to send", statusColor = problem and "dim" or "good",
		label = Draft.cod and "They pay" or "You send", value = UI.Money(Draft.money),
		valueColor = not Draft.cod and Draft.money + Draft:Postage() > GetMoney() and "bad" or "text",
		note = "and " .. UI.Money(Draft:Postage()) .. " postage",
	}
end

function Send:Press(key, item)
	if key == "X" then
		Draft:Send()
	elseif item and item.source == "newset" then
		if key == "A" then
			StartNaming()
		end
	elseif item and item.source == "never" then
		if key == "A" then
			marking = true
			ns.window:FocusOn("first") -- no such key: the top of the list
		end
	elseif item and item.source == "mark" then
		if key == "A" then
			ns.Never:Toggle(item)
			ns.window:Refresh()
		end
	elseif key == "Y" and item and (item.source == "type" or item.source == "set") then
		AskChange(item)
	elseif key == "A" and item and item.source == "set" and not item.stacks[1] then
		UIErrorsFrame:AddMessage("Nothing of this set is in your bags.", 1, 0.1, 0.1)
	elseif key == "A" and item and (item.source == "type" or item.source == "set") then
		local on = Draft:CountOn(item.stacks) < #item.stacks -- or it comes off
		Draft:ToggleMany(item.stacks)
		if item.source == "type" and not item.from then
			wholeTypes[item.key] = true
		elseif item.source == "set" then
			for kind in pairs(item.set.types) do
				wholeTypes[kind] = true
			end
		end
		if on then
			Address(item)
		end
		ns:Fire("DRAFT_CHANGED")
	elseif key == "A" and item then
		Draft:Toggle(item)
	elseif key == "Y" and item and item.source == "bag" then
		Draft:ToggleAll(item, bags)
	end
end

function Send:Hints(item)
	local list = {}
	if item and item.source == "never" then
		return { { "A", "Choose items", click = "LEFT" }, { "X", "Send" } }
	elseif item and item.source == "mark" then
		return { { "A", ns.Never:Is(item.itemID) and "Unmark" or "Mark", click = "LEFT" }, { "X", "Send" } }
	elseif item and item.source == "newset" then
		return { { "A", "Name it", click = "LEFT" }, { "X", "Send" } }
	elseif item and item.source == "set" then
		return { { "A", item.stacks[1] and Draft:CountOn(item.stacks) == #item.stacks and "Take all off" or "Attach all", click = "LEFT" }, { "X", "Send" }, { "Y", "Change..." } }
	elseif item and item.source == "type" then
		return { { "A", Draft:CountOn(item.stacks) == #item.stacks and "Take all off" or "Attach all", click = "LEFT" }, { "X", "Send" }, { "Y", "Goes to..." } }
	elseif item then
		list[1] = { "A", (item.letterSlot or item.queued) and "Take off" or "Attach", click = "LEFT" }
	end
	list[#list + 1] = { "X", "Send" }
	if item then
		list[#list + 1] = { "Y", "All of these" }
	end
	return list
end

ns:AddTab(Send)

-- Something was put on the letter from the bags while another tab is open: show it.
ns:On("DRAFT_CHANGED", function(fromGame)
	if fromGame and ns.window:IsShown() and ns.window:Tab() ~= "send" and Draft:Attached()[1] and not Draft.seen then
		Draft.seen = true
		ns.window:SetTab("send")
	elseif not Draft:Attached()[1] then
		Draft.seen = nil
	end
end)
