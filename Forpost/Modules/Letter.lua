-- An open letter, over the list: what it says or the bill of an auction, what is attached, and what you can do with it.
local ADDON, ns = ...

local UI, Theme, Kit, Mail, Taker = ns.UI, ns.Theme, ns.Kit, ns.Mail, ns.Taker

local Letter = {}
ns.Letter = Letter

ns.defaults.letterText = true

local PAD, WIDTH = 18, 688
local TILES = 78 -- height of one row of attachments
local COLUMNS = Kit.SHAPES.attached.columns

local id -- of the open letter
local root, flow, box
local buttons, at = {}, 1 -- the buttons at the bottom, and the focused one
local zone = "items" -- or "buttons"
local bill = {}
local copying -- the words that show in the box to copy from

local function Current()
	return id and Mail:Find(id)
end

local function Describe()
	ns.window:Describe()
end

local function Button(i)
	local button = buttons[i]
	if not button then
		button = UI.Panel(root, "panel", "border", "Button")
		button:SetSize(164, 36)
		button:SetPoint("BOTTOMLEFT", PAD + (i - 1) * 174, 16)
		button.name = UI.Text(button, 16, "text")
		button.name:SetPoint("CENTER")
		button.ring = CreateFrame("Frame", nil, button)
		button.ring:SetAllPoints()
		UI.Outline(button.ring, 2, "focus", "OVERLAY")
		button:SetScript("OnEnter", function()
			if not ns.Input:MouseIsResting() then
				Letter:FocusButton(i)
			end
		end)
		button:SetScript("OnClick", function()
			Letter:FocusButton(i)
			button.act()
		end)
		buttons[i] = button
	end
	return button
end

local function Build()
	root = UI.Card(ns.window.letterSlot, "bg", "border")
	root:SetAllPoints()
	root:EnableMouse(true)
	root.title = UI.Text(root, 22, "accent")
	root.title:SetPoint("TOPLEFT", PAD, -16)
	root.title:SetWidth(WIDTH - 130)
	root.title:SetJustifyH("LEFT")
	root.title:SetWordWrap(false)
	root.from = UI.Text(root, 15, "dim")
	root.from:SetPoint("TOPLEFT", PAD, -46)
	root.left = UI.Text(root, 14, "dim")
	root.left:SetPoint("TOPRIGHT", -PAD, -20)
	root.line = root:CreateTexture(nil, "ARTWORK")
	root.line:SetHeight(1)
	root.line:SetPoint("TOPLEFT", PAD, -72)
	root.line:SetPoint("TOPRIGHT", -PAD, -72)
	Theme:Paint(root.line, function(region)
		local r, g, b = Theme:Get("border")
		region:SetColorTexture(r, g, b, 0.5)
	end)
	root.body = UI.Text(root, 16, "text")
	root.body:SetPoint("TOPLEFT", PAD, -88)
	root.body:SetWidth(WIDTH)
	root.body:SetJustifyH("LEFT")
	-- The words again, in a box where they can be selected. The game lets no addon write to the clipboard.
	root.copy = Kit.TextBox(root, 200, 0, true, nil, function() Letter:FillCopy() end)
	root.copy:SetPoint("TOPLEFT", PAD, -82)
	root.copy:SetPoint("BOTTOMRIGHT", -PAD, 98)
	root.copy:SetFrameLevel(root:GetFrameLevel() + 20)
	root.copy:Hide()
	root.copyNote = UI.Text(root.copy, 16, "accent")
	root.copyNote:SetPoint("TOPLEFT", root.copy, "BOTTOMLEFT", 0, -8)
	-- An addon can't see whether the copying worked, only that the keys were pressed.
	root.copy.edit:SetScript("OnKeyDown", function(_, key)
		if copying and key == "C" and (IsControlKeyDown() or IsMetaKeyDown and IsMetaKeyDown()) then
			root.copyNote:SetText("Ctrl+C pressed. Paste with Ctrl+V, in chat or outside the game.")
		end
	end)
	root.copy.edit:SetScript("OnMouseUp", function() Letter:FillCopy() end) -- a click would undo the selection
	box = CreateFrame("Frame", nil, root)
	box:SetPoint("BOTTOMLEFT", PAD, 60)
	flow = Kit.Flow(box, {
		look = function(item)
			return { icon = item.icon, count = item.count, quality = item.quality, value = item.copper and UI.ShortMoney(item.copper) or "" }
		end,
		focus = function()
			zone = "items"
			Letter:DrawButtons()
			Describe()
		end,
		activate = function() Letter:OnButton("A", false) end,
	})
end

local function Things(letter)
	local list = {}
	if letter.money > 0 then
		list[1] = { source = "money", key = "money", copper = letter.money, icon = Mail.CoinIcon(letter.money), name = "Money" }
	end
	for _, item in ipairs(letter.items) do
		item.key = "attached:" .. item.attach
		list[#list + 1] = item
	end
	return list
end

local function Actions(letter)
	local list = {}
	if letter.canReply and letter.sender ~= UnitName("player") then
		list[1] = { "Reply", function()
			ns.Draft:Reply(letter)
			ns.window:SetTab("send", { reply = true })
		end }
	end
	if not Mail:IsMine(letter) then
		list[#list + 1] = { "Return to sender", function()
			ns.Confirm:Ask({ title = "Return this letter?", text = "Everything in it goes back to " .. letter.sender .. ".",
				{ "A", "Return", function() Mail:Return(letter.id) end } })
		end }
	else
		list[#list + 1] = { "Delete", function()
			if Mail.IsFull(letter) then
				ns.Confirm:Ask({ title = "Delete this letter?", text = "What is in it is lost for good.", { "A", "Delete", function() Mail:Delete(letter.id) end } })
			else
				Mail:Delete(letter.id)
			end
		end }
	end
	if ns.Forward:Can(letter) then
		list[#list + 1] = { "Forward", function() ns.Forward:Start(letter) end }
	end
	local words = ns.db.letterText and not Mail:Bill(letter) and Mail:Body(letter) or ""
	if words ~= "" then
		list[#list + 1] = { "Use text...", function()
			ns.Confirm:Ask({ title = "Use this text", text = "Put it in a letter of yours, or copy it\nwith Ctrl+C on a keyboard.",
				{ "A", "Put in a letter", function() Letter:Reuse(letter, words) end },
				{ "X", "Copy by keyboard", function()
					copying = words
					root.copyNote:SetText("Not copied yet: press Ctrl+C on your keyboard.")
					Letter:Refresh()
					root.copy.edit:SetFocus()
					Letter:FillCopy()
				end } })
		end }
	end
	return list
end

-- Typing in the box changes nothing: the words come back, selected.
function Letter:FillCopy()
	if copying then
		root.copy:Set(copying)
		root.copy.edit:HighlightText()
	end
end

local function StopCopying()
	copying = nil
	root.copy.edit:ClearFocus()
	root.copy:Hide()
end

-- The words go behind what you already wrote.
function Letter:Reuse(letter, words)
	local old = strtrim(ns.Draft.body)
	local new = old == "" and words or old .. "\n" .. words
	if #new > 500 then
		if old ~= "" then
			UIErrorsFrame:AddMessage("Together with what you wrote that is too long for a letter.", 1, 0.1, 0.1)
			return
		end
		new = ns.Forward.Fit(new, 500)
		ns:Print("the text was too long for one letter, so its end is missing.")
	end
	ns.Draft.body = new
	ns:Fire("DRAFT_CHANGED")
	ns.window:SetTab("send")
	ns.window:SetCategory("text", true)
end

function Letter:DrawButtons()
	for i, button in ipairs(buttons) do
		button.ring:SetShown(zone == "buttons" and i == at)
		button.name:SetThemeColor(zone == "buttons" and i == at and "accent" or "text")
	end
end

function Letter:FocusButton(i)
	zone, at = "buttons", i
	flow:SetActive(false)
	self:DrawButtons()
	Describe()
end

local function DrawBill(rows)
	local count = rows and #rows or 0
	for i = 1, math.max(count, #bill) do
		local line = bill[i]
		if not line and rows[i] then
			line = { name = UI.Text(root, 17, "dim"), value = UI.Text(root, 17, "text") }
			line.name:SetPoint("TOPLEFT", PAD, -88 - (i - 1) * 27)
			line.value:SetPoint("TOPLEFT", PAD + 190, -88 - (i - 1) * 27)
			bill[i] = line
		end
		local row = rows and rows[i]
		line.name:SetShown(row and true or false)
		line.value:SetShown(row and true or false)
		if row then
			line.name:SetText(row[1])
			local value = row[2]
			line.value:SetText(type(value) == "number" and (value < 0 and "- " or "") .. UI.Money(math.abs(value)) or value)
			line.value:SetThemeColor(type(value) == "number" and value < 0 and "bad" or row[3] and "good" or "text")
		end
	end
end

function Letter:Refresh()
	local letter = Current()
	if not letter then
		self:Close() -- emptied, returned or deleted
		return
	end
	local left, soon = Mail.TimeLeft(letter)
	root.title:SetText(letter.about and letter.subject or letter.title)
	root.from:SetText("From " .. letter.sender .. (letter.returned and " (came back to you)" or ""))
	root.left:SetText((Mail:IsMine(letter) and "Deleted in " or "Goes back in ") .. left)
	root.left:SetThemeColor(soon and "bad" or "dim")
	local rows = Mail:Bill(letter)
	DrawBill(rows)
	local text = Mail:Body(letter) -- also for a bill: this is what marks it as read
	text = not rows and text or ""
	root.body:SetText(rows and "" or text ~= "" and text or "There is nothing written in this letter.")
	root.body:SetThemeColor(text ~= "" and "text" or "dim")

	root.copy:SetShown(copying ~= nil)
	root.body:SetShown(not copying)
	box:SetShown(not copying)
	if copying then
		root.copy:Set(copying)
	end

	local things = Things(letter)
	local lines = math.ceil(#things / COLUMNS)
	box:SetSize(WIDTH, math.max(1, 24 + lines * TILES))
	flow:Set(things[1] and { { name = "Inside", items = things } } or {}, "attached")
	local actions = Actions(letter)
	for i, action in ipairs(actions) do
		local button = Button(i)
		button.name:SetText(action[1])
		button.act = action[2]
		button:Show()
	end
	for i = #actions + 1, #buttons do
		buttons[i]:Hide()
	end
	self.count = #actions
	at = math.min(at, #actions)
	if zone == "items" and not things[1] then
		zone = "buttons"
	end
	flow:SetActive(zone == "items")
	self:DrawButtons()
end

function Letter:IsOpen()
	return id ~= nil
end

function Letter:Open(letter)
	ns:Timed("Opened a letter", self.Show, self, letter)
end

function Letter:Show(letter)
	if not root then
		Build()
	end
	id, zone, at, copying = letter.id, "items", 1, nil
	flow:Rewind()
	ns.window.letterSlot:Show()
	ns.Input:Push(self)
	self:Refresh()
	Describe()
end

function Letter:Close()
	if id then
		id = nil
		StopCopying()
		ns.window.letterSlot:Hide()
		ns.Input:Pop(self)
		ns.window:Dirty()
		ns.Hints:Refresh()
	end
end

-- The attached item that has the focus.
function Letter:Item()
	local item = flow and flow:Item()
	return item and item.source == "letter" and item or nil
end

function Letter:Owner()
	return flow:Owner()
end

function Letter:About()
	local letter = Current()
	if not letter then
		return nil
	end
	local item = self:Item()
	if item then
		return ns.Panel.AboutItem(item, { label = letter.cod > 0 and "Price of the letter" or "", value = letter.cod > 0 and UI.Money(letter.cod) or "",
			valueColor = letter.cod > GetMoney() and "bad" or "text" })
	end
	return ns.Inbox:About(letter)
end

function Letter:Hints()
	local letter, list = Current(), {}
	if not letter then
		return list
	elseif copying then
		return { { "A", "Done" } }
	end
	if zone == "buttons" then
		list[1] = { "A", buttons[at] and buttons[at].name:GetText() or "Choose" }
	else
		list[1] = { "A", letter.cod > 0 and "Pay..." or "Take this", click = "LEFT" }
	end
	if Taker:IsRunning() then
		list[#list + 1] = { "X", "Stop" }
	elseif Mail.IsFull(letter) then
		list[#list + 1] = { "X", letter.cod > 0 and "Pay..." or "Take all" }
	end
	if zone == "items" and self:Item() then
		list[#list + 1] = { "Y", "Link in chat..." }
	end
	flow:AddHints(list)
	return list
end

function Letter:UsesStick()
	return Current() ~= nil and not copying and flow:UsesStick()
end

function Letter:OnButton(key, isRepeat)
	local letter = Current()
	if not letter then
		self:Close()
	elseif copying then
		if key == "A" or key == "B" then
			StopCopying()
			self:Refresh()
			ns.Hints:Refresh()
		end
	elseif ns.Layout.JUMPS[key] then
		flow:Jump(key)
	elseif key == "UP" and zone == "buttons" then
		if flow.focus then
			flow:Focus(flow.focus)
		end
	elseif zone == "buttons" and (key == "LEFT" or key == "RIGHT") then
		self:FocusButton(math.max(1, math.min(self.count, at + (key == "LEFT" and -1 or 1))))
	elseif key == "DOWN" and zone == "items" and flow.focus and flow.focus.line == #flow.pages[flow.focus.page].lines then
		self:FocusButton(at)
	elseif key == "UP" or key == "DOWN" or key == "LEFT" or key == "RIGHT" then
		flow:Move(key)
	elseif isRepeat then
		return
	elseif key == "B" then
		self:Close()
	elseif key == "RS" then
		ns.window:ToggleCompare()
	elseif key == "VIEW" then
		ns.Bags:Switch()
	elseif key == "A" and zone == "buttons" then
		buttons[at].act()
	elseif key == "Y" and zone == "items" and self:Item() then
		ns.History.Share(self:Item())
	elseif key == "X" and Taker:IsRunning() then
		Taker:Stop()
	elseif (key == "A" or key == "X") and Mail.IsFull(letter) then
		local item = key == "A" and flow:Item()
		if letter.cod > 0 then
			ns.Inbox:AskPay(letter)
		elseif letter.gm and not Mail.CanTake(letter) then
			Taker:Start({ letter }, { paid = letter.id, only = item and item.attach })
		elseif item then
			Taker:Start({ letter }, { only = item.source == "money" and "money" or item.attach })
		else
			Taker:Start({ letter })
		end
	elseif key == "MENU" then
		self:Close()
		ns.Options:Open()
	end
end
