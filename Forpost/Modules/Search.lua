-- The Search tab: letters here and on your other characters by a part of the sender, the subject or an item's name.
local ADDON, ns = ...

local UI, Kit, Mail = ns.UI, ns.Kit, ns.Mail

local Search = { key = "search", name = "Search", order = 50, steps = "Where" }
ns.Search = Search

ns.defaults.search = true

function Search.when()
	return ns.db.search
end

local text = ""
local page

local function Has(letter, words)
	local all = { letter.sender or "", letter.subject or "", letter.title or "" }
	if letter.who then -- something you sent
		all = { letter.who, letter.from or "", letter.subject or "", letter.body or "" }
	end
	for _, item in ipairs(letter.items) do
		all[#all + 1] = item.name or ""
	end
	local hay = strlower(table.concat(all, "\n"))
	for word in words:gmatch("%S+") do
		if not hay:find(word, 1, true) then
			return false
		end
	end
	return true
end

-- Groups of the letters that fit. where: "all", "here", "others" or "sent".
local function Results(where)
	local words, groups = strlower(strtrim(text)), {}
	if words == "" then
		return groups
	end
	local function Group(key, name, letters)
		local items = {}
		for _, letter in ipairs(letters) do
			if Has(letter, words) then
				items[#items + 1] = letter
			end
		end
		if items[1] then
			groups[#groups + 1] = { key = key, name = name, items = items }
		end
	end
	if where == "all" or where == "here" then
		Group("here", "This mailbox", Mail:Letters())
	end
	if (where == "all" or where == "others") and ns.db.elsewhere then
		for _, box in ipairs(ns.Characters:Boxes()) do
			Group("who:" .. box.name, box.name, box.letters)
		end
	end
	if (where == "all" or where == "sent") and ns.Sent.IsOn() then
		local items, list = {}, ns.db.sentMail
		for i = #list, 1, -1 do
			if Has(list[i], words) then
				items[#items + 1] = ns.History.Item(list[i], i)
			end
		end
		if items[1] then
			groups[#groups + 1] = { key = "sent", name = "Sent mail", items = items }
		end
	end
	return groups
end

local function Count(where)
	local count = 0
	for _, group in ipairs(Results(where)) do
		count = count + #group.items
	end
	return strtrim(text) ~= "" and count or ""
end

local function Focused()
	return page and page.at == "list" and page.flow:Item() or nil
end

local function Home(letter) -- the tab that knows about it
	return letter.source == "elsewhere" and ns.Characters or letter.source == "entry" and ns.History or ns.Inbox
end

local function Build()
	page = CreateFrame("Frame", nil, ns.window)
	page:SetSize(536, 436)
	page.at = "box"
	page.box = Kit.TextBox(page, 40, 60, false, function() end, function(typed)
		text = typed
		page.flow:Rewind()
		page:Refresh()
		ns.window:DrawSide()
	end)
	page.box:SetPoint("TOPLEFT")
	page.box:SetPoint("TOPRIGHT")
	page.box.hint:SetText("Part of a name, a subject or an item")
	page.list = CreateFrame("Frame", nil, page)
	page.list:SetPoint("TOPLEFT", 0, -52)
	page.list:SetSize(536, 384)
	page.flow = Kit.Flow(page.list, {
		look = function(letter) return Home(letter):Look(letter) end,
		focus = function()
			page.at = "list"
			page.box.ring:Hide()
			ns.window:Entered()
			ns.window:Describe()
		end,
		activate = function(letter, button)
			page:OnButton(button == "RightButton" and "X" or "A", false)
		end,
	})

	local function Down()
		if page.flow.focus then
			page.flow:Focus(page.flow.focus)
		end
	end

	function page:Refresh()
		self.box:Set(text)
		self.flow:Set(Results(self.where), "list", strtrim(text) ~= "" and "No letter fits that." or "Finds letters here"
			.. (ns.db.elsewhere and " and on your other characters." or "."))
	end

	function page:Focus(on)
		self:Refresh()
		if self.at == "list" and not self.flow.focus then
			self.at = "box"
		end
		self.flow:SetActive(on and self.at == "list")
		self.box.ring:SetShown(on and self.at == "box" or false)
		if not on then
			self.box.edit:ClearFocus()
		end
	end

	-- The letters stay above the keyboard, fewer at a time.
	local function Room(typing)
		page.list:SetHeight(384 - (typing and ns.Keyboard.HEIGHT + 4 or 0))
		page:Refresh()
	end

	function page:Write()
		if ns.Keyboard:Open({ box = self.box, most = 60, page = self, done = Down, up = Down, close = function() Room(false) end }) then
			Room(true)
		else
			self.box.edit:SetFocus()
		end
	end

	function page:Typing()
		return self.box.edit:HasFocus()
	end

	function page:OnButton(key, isRepeat)
		local letter = Focused()
		if self.box.edit:HasFocus() and (key == "A" or key == "B" or key == "DOWN") then
			self.box.edit:ClearFocus()
			if key ~= "B" then
				Down()
			end
			return true
		elseif self.at == "box" then
			if key == "A" then
				if not isRepeat then
					self:Write()
				end
				return true
			elseif key == "DOWN" then
				Down()
				return true
			elseif key == "Y" and text ~= "" then
				self.box:Type("")
				ns.window:Describe()
				return true
			end
			return key == "UP" or key == "RIGHT"
		elseif key == "UP" and self.flow.focus and self.flow.focus.page == 1 and self.flow.focus.line == 1 then
			self.at = "box"
			self:Focus(true)
			ns.window:Describe()
			return true
		elseif key == "UP" or key == "DOWN" or key == "LEFT" or key == "RIGHT" then
			return self.flow:Move(key) ~= "side"
		elseif isRepeat then
			return false
		elseif letter and letter.source ~= "elsewhere" and (key == "A" or key == "X") then
			Home(letter):Press(key, letter)
			return true
		end
		return key == "A" or key == "X" or key == "Y"
	end

	function page:Hints()
		local letter = Focused()
		if self.box.edit:HasFocus() then
			return { { "A", "Done" } }
		elseif letter and letter.source ~= "elsewhere" then
			local list = {}
			for _, hint in ipairs(Home(letter):Hints(letter)) do
				if hint[1] ~= "Y" then
					list[#list + 1] = hint
				end
			end
			return list
		elseif letter then
			return {}
		end
		return text ~= "" and { { "A", "Type" }, { "Y", "Empty" } } or { { "A", "Type" } }
	end
end

function Search:Open()
	if page then
		page.at = "box"
		page.flow:Rewind()
	end
end

function Search:Close()
	if page then
		page:Focus(false)
	end
end

function Search:Start()
	ns.window:SetCategory("all", true)
end

function Search:Side()
	local list = { { key = "all", name = "All", note = Count("all"), icon = "Interface\\Icons\\INV_Misc_Spyglass_02" } }
	if ns.db.elsewhere then
		list[2] = { key = "here", name = "This mailbox", note = Count("here"), icon = "Interface\\Icons\\INV_Letter_15" }
		list[3] = { key = "others", name = "Others", note = Count("others"), icon = "Interface\\Icons\\INV_Misc_GroupLooking" }
	end
	if ns.Sent.IsOn() then
		list[#list + 1] = { key = "sent", name = "Sent mail", note = Count("sent"), icon = "Interface\\Icons\\INV_Letter_11" }
	end
	return list
end

function Search:Notes(rows)
	for _, row in ipairs(rows) do
		if not row.action then
			row.note = Count(row.key)
		end
	end
end

function Search:Fill(key)
	if not page then
		Build()
	end
	page.where = key
	return page
end

function Search:About(_, row)
	local letter = Focused()
	if row and row.about then
		return { key = row.key, icon = row.icon, name = row.name, lines = { { row.about, nil, "text" } } }
	elseif letter then
		return Home(letter):About(letter)
	end
	return { key = "search", icon = "Interface\\Icons\\INV_Misc_Spyglass_02", name = "Search", lines = {
		{ "Looks at who sent a letter, its subject, and the names of the items in it. For mail you sent it looks at the text too. With several words, all of them have to fit.", nil, "text" }, { "" },
		{ ns.db.elsewhere and "Your other characters' mail is as it was when each last opened a mailbox." or "", nil, "dim" } } }
end

function Search:Press() end

function Search:Hints()
	return {}
end

ns:AddTab(Search)

ns:On("WINDOW_HIDDEN", function() text = "" end)
