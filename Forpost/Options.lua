-- Two screens drawn over the window: options, and yes/no questions.
local ADDON, ns = ...

local UI, Theme = ns.UI, ns.Theme

---------------------------------------------------------------------------------------------------------------
-- Options
---------------------------------------------------------------------------------------------------------------

local Options = {}
ns.Options = Options

local SECTIONS = {
	{ key = "look", name = "Look" },
	{ key = "filter", name = "View and sort" },
	{ key = "mail", name = "Functions" },
	{ key = "send", name = "Send and take" },
	{ key = "controls", name = "Controller" },
	{ key = "others", name = "Other addons" },
	{ key = "profile", name = "Profile" },
}

local ON_OFF = { "On", "Off" }

local source -- where "Copy settings from" would copy from

local function FillSources(row)
	row.values, row.labels = ns.Profile:Sources()
	for _, key in ipairs(row.values) do
		if key == source then
			return
		end
	end
	source = row.values[1]
end

local ROWS = {
	{ section = "look", key = "follow", name = "Look and buttons", changesRows = true, values = { true, false }, labels = { "Shared by all addons", "Its own" },
		when = function() return AxiosMoiraiShared:Several() end,
		help = "Shared: a theme, border or button setting you change here changes in all our addons." },
	ns.Skin.optionRow,
	ns.Skin.classRow,
	ns.Skin.colorRow,
	ns.Skin.artRow,
	ns.Borders.optionRow,
	{ section = "look", key = "scale", name = "Window size", values = { 0.8, 0.9, 1, 1.1, 1.2, 1.3, 1.4, 1.5 },
		labels = { "80%", "90%", "100%", "110%", "120%", "130%", "140%", "150%" } },
	{ section = "look", key = "minimap", name = "Button at the minimap", values = { true, false }, labels = ON_OFF,
		help = "Opens these options. So do /forpost and the game's own list of addons at the minimap.",
		onChange = function() ns:PlaceMinimapButton() end },

	{ section = "filter", key = "view", name = "Show letters as", values = { "list", "grid" }, labels = { "List with names", "Grid" } },
	{ section = "filter", key = "order", name = "Sort letters by", values = { "newest", "expires", "sender", "money" },
		labels = { "Newest", "Leaving soonest", "Sender", "Money" } },
	{ section = "filter", key = "show", name = "Show", values = { "all", "full", "unread" }, labels = { "All letters", "Only with something in them", "Only unread" } },
	{ section = "filter", key = "bagView", name = "Show your bags as", values = { "grid", "list" }, labels = { "Grid", "List with names" }, help = "On the Send tab." },
	{ section = "filter", key = "compare", name = "Compare automatically", values = { true, false }, labels = ON_OFF,
		help = "Shows what you wear beside the window when you look at a weapon or armor. Pressing the right stick shows or hides it either way.",
		onChange = function() ns.window:ForgetCompare() end },

	-- What this addon does itself and another mail addon may do too. handled: see Others in MailPartners.lua. also: what to mention.
	{ section = "mail", key = "recentNames", name = "Recent names", values = { true, false }, labels = ON_OFF, handled = "names", also = "names", off = false, both = " keeps these too. No name shows twice.",
		help = "Lists the names you wrote to last, under To. Your own characters and names you pin always show." },
	{ section = "mail", key = "autoTake", name = "Take when the mailbox opens", values = { "off", "sold", "all" }, labels = { "Nothing", "Money from sales", "Everything" },
		handled = "autoTake", off = "off", help = "Letters that ask for payment and letters from Game Masters always wait for you." },
	{ section = "mail", key = "forward", name = "Forward letters", values = { true, false }, labels = ON_OFF, also = "forward",
		help = "Adds Forward to an open letter: what is in it goes to your bags and then on a new letter, for you to send." },
	{ section = "mail", key = "returnTicked", name = "Return ticked letters", values = { true, false }, labels = ON_OFF, also = "returning",
		help = "While letters are ticked, a button on the left sends them all back to their senders. It asks first." },
	{ section = "mail", key = "clearEmpty", name = "Clear emptied letters", values = { true, false }, labels = ON_OFF,
		help = "A letter you opened stays behind when it is emptied. This deletes it if nothing is left in it and it has no words, or its words went along when you forwarded it." },
	{ section = "mail", key = "keepHistory", name = "History", values = { true, false }, labels = ON_OFF, also = "history",
		help = "The History tab: what this character took and sent. Off also stops writing it down." },
	{ section = "mail", key = "elsewhere", name = "Mail on other characters", values = { true, false }, labels = ON_OFF,
		help = "The Characters tab: what waited in each one's mailbox when you last opened it, and how long it stays." },
	{ section = "mail", key = "sentTogether", name = "Sent mail of all characters", values = { true, false }, labels = ON_OFF, also = "history",
		help = "One list of what every character sent, in the History tab and in Search. It needs History to be on." },
	{ section = "mail", key = "letterText", name = "Use a letter's text", values = { true, false }, labels = ON_OFF,
		help = "Adds \"Use text...\" to an open letter: put its words in a letter of yours, or select them for Ctrl+C." },
	{ section = "mail", key = "soonDays", name = "\"Leaving soon\" means", values = { 1, 2, 3, 5, 7, 10 }, labels = { "Within a day", "2 days", "3 days", "5 days", "7 days", "10 days" },
		help = "Letters that leave sooner than this are marked, and a button on the left takes them all." },
	{ section = "mail", key = "tellSoon", name = "Say when letters leave soon", values = { true, false }, labels = ON_OFF,
		help = "One line in the chat when you open a mailbox with such letters in it." },
	{ section = "mail", key = "search", name = "Search", values = { true, false }, labels = ON_OFF,
		help = "The Search tab: finds letters here and on your other characters by sender, subject or item." },
	{ section = "mail", key = "requests", name = "Requests between characters", values = { true, false }, labels = ON_OFF,
		help = "The Requests tab: ask on one character for what another carries. Off also stops writing down what they carry." },
	{ section = "mail", key = "byProfession", name = "Suggest names by profession", values = { true, false }, labels = ON_OFF,
		help = "Under Send, By type: cloth goes to your best tailor, herbs to your best alchemist, unless you chose someone. It fills in the name only when there is none." },
	{ section = "mail", key = "metPeople", name = "Recently met players", values = { true, false }, labels = ON_OFF,
		help = "Lists who was in your group, traded or whispered with you, under To. Off also stops writing them down." },
	{ section = "mail", key = "friendNames", name = "Friends' characters", values = { true, false }, labels = ON_OFF,
		help = "Lists characters your Battle.net friends were seen on, under To. The game tells them only while a friend is online. It keeps the characters, not whose they are." },
	{ section = "mail", key = "friendOwners", name = "Say whose character it is", values = { true, false }, labels = ON_OFF,
		help = "Shows the Battle.net friend beside their character while they are online. This can be a real name, and it is then in your screenshots and streams too. It is never saved.",
		onChange = function() ns.Friends:Scan() end },
	{ section = "mail", key = "neverOn", name = "Items never attached", values = { true, false }, labels = ON_OFF,
		help = "Choose them under Send, By type, \"Never attach...\". Off attaches them again but keeps your choice." },
	{ section = "mail", key = "blockTrades", name = "Decline trades at the mailbox", values = { true, false }, labels = ON_OFF, handled = "trades", off = false,
		help = "Declines trade requests while a mailbox is open. Your own setting in the game comes back when it closes.",
		onChange = function() ns:TradesChanged() end },
	{ section = "mail", key = "blockPetitions", name = "Hide guild charters at the mailbox", values = { true, false }, labels = ON_OFF, handled = "petitions", off = false,
		help = "While a mailbox is open, guild charters that others ask you to sign don't pop up. Your own charter doesn't open then either.",
		onChange = function() ns:PetitionsChanged() end },

	{ section = "send", key = "ask", name = "Ask before sending", values = { "important", "always", "never" }, labels = { "When it matters", "Always", "Never" },
		help = "It matters with money, a price, rare items, or a name that is on none of your lists. The game has its own question for strangers." },
	{ section = "send", key = "keepFree", name = "Keep bag slots free", values = { 0, 1, 2, 4, 8, 12 }, labels = { "None", "1", "2", "4", "8", "12" },
		help = "Taking items stops when only this many are left. Money is always taken." },

	{ section = "controls", key = "bumpers", name = "Bumpers change", values = { "tabs", "categories" }, labels = { "Tabs", "Categories" },
		help = "The triggers do the other one." },
	{ section = "controls", key = "buttons", name = "Button icons", values = { "auto", "xbox", "playstation", "generic" },
		labels = { "Automatic", "Xbox", "PlayStation", "Generic" },
		help = "Automatic follows your controller, and uses Controller Forever's pictures while the theme mirrors it. Generic shows where a button is, without a brand's symbols." },
	{ section = "controls", key = "keyboard", name = "On-screen keyboard", values = { true, false }, labels = ON_OFF,
		help = "Comes up when you pick a text box with the controller. Turn it off if you type with something else." },

	-- One row for each thing another addon brings. `addon` is its folder: without it the row says that it isn't running.
	{ section = "others", addon = "Posty_Forever", key = "postyNames", name = "Posty Forever: names", values = { true, false }, labels = ON_OFF,
		help = "Adds your characters, contacts, pinned and recent names from Posty Forever to the To list." },
	{ section = "others", addon = "Posty_Forever", name = "Posty Forever: copy everything", verb = "Copy", changesRows = true, values = { 1 },
		fill = function(row) row.labels = { ns.db.postyCopied and "Copied " .. date("%d %B", ns.db.postyCopied) or "Not copied yet" } end,
		get = function() return 1 end, set = function() end, press = function() ns.PostyCopy:Run() end,
		ask = "Press again to copy. Posty's own data stays as it is, and names you already have don't come twice.", done = function() return ns.PostyCopy.words end,
		help = "Names, pins, notes, friends' characters, sent mail and items it never attaches come into Forpost. Do this before you turn Posty off." },
	{ section = "others", addon = "ForeverProfiteer", key = "profiteerPicks", name = "Forever Profiteer: item picks", values = { true, false }, labels = ON_OFF,
		help = "Adds what it would disenchant or sell at the auction house to the top of \"By type\" on the Send tab." },
	{ section = "others", addon = "ForeverProfiteer", key = "profiteerSend", name = "Forever Profiteer: send buttons", values = { true, false }, labels = ON_OFF,
		help = "Adds its buttons that mail those items by themselves, for each character you picked in its own settings." },
	{ section = "others", addon = "ForeverProfiteer", key = "profiteerNames", name = "Forever Profiteer: names", values = { true, false }, labels = ON_OFF,
		help = "Adds the characters picked in its settings to the To list, under Contacts." },
	{ section = "others", addon = "ForeverProfiteer", key = "profiteerCover", name = "Forever Profiteer: hide its buttons", values = { true, false }, labels = ON_OFF,
		help = "Its Collect all and Gold only buttons would lie on this window. Off leaves them on the screen.",
		onChange = function() ns.MailPartners:Recover() end },
	{ section = "others", addon = "ControllerForever", name = "Controller Forever: bags", values = { true }, labels = { "Always" }, get = function() return true end, set = function() end,
		help = "Its bags make room for this window and hand the controller back and forth. This has no switch, because both would want the controller at once." },

	{ section = "profile", name = "This character uses", values = { false, true }, labels = { "Shared settings", "Its own settings" }, changesRows = true,
		get = function() return ns.Profile:IsOwn() end, set = function(own) ns.Profile:SetOwn(own) end,
		help = "Its own settings start as they are now, and changes then stay on this character. The names you can write to are the same for all." },
	-- Left and right only choose. A copies, after a second press.
	{ section = "profile", name = "Copy settings from", fill = FillSources, verb = "Copy",
		when = function() return ns.Profile:Sources()[1] ~= nil end,
		get = function() return source end, set = function(key) source = key end,
		press = function() ns.Profile:Copy(source) end,
		ask = "Press again to copy. It replaces the settings this character has now.", done = "Copied. This character has its own settings now.",
		help = "Lists every character that has its own settings. Copying gives this character its own too." },
}

local armed, copied -- "Copy" was pressed once, or twice, on the selected row
local open, section, selected = false, 1, 1 -- selected is a place in `rows`
local slot -- the frame they are open in: a part of the mail window, or a window of their own
local alone -- that window
local rows = {} -- the open section's rows
local root, lines, buttons, pageText, help
local LINE, TOP, SIDE, FOOT = 44, 54, 176, 66 -- row height, first row, width of the sections, room for the help text
local title, before, after -- heading; before and after: the buttons beside it in the small layout, instead of the column
local small

-- Another file can add its own setting: { section, key, name, values, labels, help, onChange }. Set
-- ns.defaults[key] too. handled and off are for automation: see Options:Value.
function Options:AddRow(row)
	ROWS[#ROWS + 1] = row
end

local function Find(key)
	for _, row in ipairs(ROWS) do
		if row.key == key then
			return row
		end
	end
end

-- The addon that already does what this row is about, or nil.
local function Handler(row)
	if row.handled and ns.Others then
		local ok, name = pcall(ns.Others.Handles, ns.Others, row.handled)
		return ok and name or nil
	end
end

-- What a setting comes down to: its "off" value while another addon does the same job, unless the player
-- turned ours on anyway.
function Options:Value(key)
	local row = Find(key)
	if row and row.handled and not (ns.db.anyway and ns.db.anyway[key]) and Handler(row) then
		return row.off
	end
	return ns.db[key]
end

local function Current(row)
	if row.get then
		return row.get()
	end
	return Options:Value(row.key)
end

-- The addon of a row isn't running, so there is nothing to switch.
local function Missing(row)
	return row.addon and not C_AddOns.IsAddOnLoaded(row.addon) or false
end

local function PageOf(i)
	local fit = math.max(1, math.floor((slot:GetHeight() - TOP - FOOT) / LINE))
	return fit, math.floor((i - 1) / fit) * fit
end

-- at: the row to start on, or nil for the first one.
local function OpenSection(i, at)
	section, rows = i, {}
	for _, row in ipairs(ROWS) do
		if (row.section or "look") == SECTIONS[i].key
			and (not row.when or row.when()) then
			if row.fill then
				row:fill()
			end
			rows[#rows + 1] = row
		end
	end
	selected = math.min(at or 1, #rows)
	if not at then
		armed, copied = nil, nil
	end
end

-- For the shared page of all our addons: the sections, and what is in one of them.
function Options:Sections()
	return SECTIONS
end

function Options:Rows(key)
	local list = {}
	for _, row in ipairs(ROWS) do
		if (row.section or "look") == key and (not row.when or row.when()) then
			if row.fill then
				row:fill()
			end
			list[#list + 1] = row
		end
	end
	return list
end

local Draw, Change, Press, SetHints

local function Select(i)
	selected, armed, copied = i, nil, nil
end

local function PlaceLine(line)
	line:SetPoint("TOPLEFT", SIDE + 14, -TOP - (line.n - 1) * LINE)
	line:SetPoint("TOPRIGHT", small and -14 or -16, -TOP - (line.n - 1) * LINE)
	line:SetHeight(LINE - 6)
end

local function Line(n)
	local line = UI.Panel(root, "panel", "border", "Button")
	line.n = n
	PlaceLine(line)
	line.name = UI.Text(line, 17, "text")
	line.name:SetPoint("LEFT", 14, 0)
	line.also = UI.Text(line, 13, "dim")
	line.also:SetPoint("LEFT", line.name, "RIGHT", 14, -1)
	line.value = UI.Text(line, 16, "text")
	line.value:SetPoint("RIGHT", -14, 0)
	line.focus = CreateFrame("Frame", nil, line)
	line.focus:SetAllPoints()
	UI.Outline(line.focus, 2, "focus", "OVERLAY")
	line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	line:SetScript("OnEnter", function()
		if not ns.Input:MouseIsResting() then
			if selected ~= line.row then
				Select(line.row)
			end
			Draw()
		end
	end)
	line:SetScript("OnClick", function(_, button)
		if selected ~= line.row then
			Select(line.row)
		end
		if button == "RightButton" then
			Change(selected, -1)
		else
			Press()
		end
	end)
	lines[n] = line
	return line
end

-- In the mail window's small layout the sections are one line above the rows. Without a mailbox there is always room.
local function Arrange()
	small = slot:GetWidth() < 500
	if small then
		LINE, TOP, SIDE, FOOT = 40, 48, 0, 92
	else
		LINE, TOP, SIDE, FOOT = 44, 54, 176, 66
	end
	for _, line in ipairs(lines) do
		PlaceLine(line)
	end
	for _, button in ipairs(buttons) do
		button:SetShown(not small)
	end
	before:SetShown(small)
	after:SetShown(small)
	title:SetPoint("TOPLEFT", small and 46 or 16, small and -15 or -16)
	help:SetPoint("BOTTOMLEFT", SIDE + 18, 14)
	help:SetWidth(slot:GetWidth() - SIDE - (small and 36 or 40))
end

-- What a row says about its setting, whether it can't be changed now, and a remark beside its name or nil.
function Options:Show(row)
	if Missing(row) then
		return "Not running", true
	end
	local current, label = Current(row), nil
	for v, value in ipairs(row.values) do
		if value == current then
			label = row.labels[v]
		end
	end
	local by = Handler(row)
	if by and current == row.off then
		label = "By " .. by
	end
	local also, short = nil, nil
	if row.also and not by then
		also, short = ns.Others:Also(row.also)
	end
	return label or tostring(current), false, also and also .. ": " .. short or nil
end

-- The text below the rows, and whether it is worth a brighter colour. armed, done: its button was pressed once, or twice.
function Options:Help(row, armed, done)
	local other = Handler(row)
	if other then
		return other .. (self:Value(row.key) == row.off and " does this, so ours is off. You can still turn it on: left or right."
			or row.both or " does this too, so it may happen twice."), true
	end
	local text = armed and row.ask or done and (type(row.done) == "function" and row.done() or row.done) or row.help or ""
	local also, _, more = nil, nil, nil
	if row.also then
		also, _, more = ns.Others:Also(row.also)
	end
	return also and text .. "\n" .. also .. " " .. more or text, armed
end

function Draw()
	if small ~= (slot:GetWidth() < 500) then
		Arrange()
	end
	title:SetText(small and SECTIONS[section].name or "Options")
	for i, button in ipairs(buttons) do
		button.glow:SetShown(i == section)
		button.name:SetThemeColor(i == section and "accent" or "text")
	end
	local fit, before = PageOf(selected)
	pageText:SetPages(before / fit + 1, math.ceil(#rows / fit))
	for n = 1, math.max(fit, #lines) do
		local i = before + n
		local row = n <= fit and rows[i]
		local line = lines[n] or row and Line(n)
		if line then
			line:SetShown(row and true or false)
		end
		if row then
			line.row = i
			line.name:SetText(row.name)
			line.name:SetThemeColor(i == selected and "accent" or "text")
			line.focus:SetShown(i == selected)
			local label, dimmed, also = Options:Show(row)
			line.also:SetText(not small and also or "")
			line.value:SetText((dimmed or #row.values == 1) and label or "<  " .. label .. "  >")
			line.value:SetThemeColor(dimmed and "dim" or "text")
		end
	end
	local text, important
	if rows[selected] then
		text, important = Options:Help(rows[selected], armed, copied)
	end
	help:SetText(text or "")
	help:SetThemeColor(important and "accent" or "dim")
	SetHints()
end

-- Everything that follows a change, on this page and behind it.
local function Changed(row)
	if not open then
		return -- the change closed our window
	end
	if row.changesRows or row.press then
		OpenSection(section, selected)
	end
	Theme:Apply() -- also redraws the window behind
	if ns.window:IsShown() then
		ns.window:Place()
	else
		alone:Place()
	end
	Draw()
end

-- A: the next value, or what the row does.
function Press()
	local row = rows[selected]
	if row and Missing(row) then
		return
	elseif not (row and row.press) then
		Change(selected, 1)
	elseif not armed then
		armed, copied = true, nil
		Draw()
	else
		armed, copied = nil, true
		row.press()
		Changed(row)
	end
end

-- Sets a row to its next value, without drawing anything.
function Options:Step(row, step)
	if Missing(row) then
		return
	end
	local current, at = Current(row), 1
	for v, value in ipairs(row.values) do
		if value == current then
			at = v
		end
	end
	local new = row.values[(at - 1 + step) % #row.values + 1]
	if row.set then
		row.set(new)
	else
		-- Going back to what another addon handles is not the same as off for good: ours comes back when that addon is gone.
		ns.db[row.key] = row.handled and row.off ~= ns.defaults[row.key] and new == false and Handler(row) and true or new
	end
	if row.handled then
		ns.db.anyway = ns.db.anyway or {}
		ns.db.anyway[row.key] = Handler(row) and new ~= row.off or nil
	end
	if row.onChange then
		row.onChange(new)
	end
end

function Change(i, step)
	local row = rows[i]
	if row and not Missing(row) then
		armed, copied = nil, nil
		Options:Step(row, step)
		Changed(row)
	end
end

function SetHints()
	local hints = { { "UP", "" }, { "DOWN", "Choose" }, { "LEFT", "" }, { "RIGHT", "Change" }, { "LB", "" }, { "RB", "Section" } }
	if Options:UsesStick() then
		hints[#hints + 1] = { "LT", "" }
		hints[#hints + 1] = { "RT", "" }
		hints[#hints + 1] = { "STICKPAGE", "Page" }
	end
	local row = rows[selected]
	if row and row.press then
		hints[#hints + 1] = { "A", row.verb }
	end
	hints[#hints + 1] = { "B", slot == ns.window.optionsSlot and "Back" or "Close" }
	ns.Hints:Set(hints)
end

local function ShowSection(i)
	OpenSection(i)
	Draw()
end

local function Build()
	root = UI.Card(slot, "bg", "border")
	root:EnableMouse(true)
	title = UI.Text(root, 22, "accent")
	before, after = UI.Glyph(root, 24, "LB"), UI.Glyph(root, 24, "RB")
	before:SetPoint("TOPLEFT", 14, -14)
	after:SetPoint("LEFT", title, "RIGHT", 12, 0)
	pageText = UI.PageText(root, 14)
	pageText:SetPoint("TOPRIGHT", -20, -22)
	help = UI.Text(root, 15, "dim")
	help:SetJustifyH("LEFT")
	lines, buttons = {}, {}
	for i, info in ipairs(SECTIONS) do
		local button = UI.Panel(root, "panel", "border", "Button")
		button:SetSize(SIDE - 14, LINE - 6)
		button:SetPoint("TOPLEFT", 14, -TOP - (i - 1) * LINE)
		button.glow = button:CreateTexture(nil, "ARTWORK")
		button.glow:SetPoint("TOPLEFT", 2, -2)
		button.glow:SetPoint("BOTTOMRIGHT", -2, 2)
		Theme:Paint(button.glow, function(region)
			local r, g, b = Theme:Get("accent")
			region:SetColorTexture(r, g, b, 0.22)
		end)
		button.name = UI.Text(button, 16, "text")
		button.name:SetPoint("LEFT", 12, 0)
		button.name:SetText(info.name)
		button:SetScript("OnClick", function() ShowSection(i) end)
		buttons[i] = button
	end
end

function Options:UsesStick()
	return #rows > (PageOf(1))
end

function Options:OnButton(key, isRepeat)
	if ns.Layout.JUMPS[key] then -- no headings here, so every way turns the page
		local fit, top = PageOf(selected)
		local first = top + 1 + ((key == "NEXT" or key == "NEXTPAGE") and fit or -fit)
		if rows[first] then
			Select(first)
			Draw()
		end
	elseif key == "UP" or key == "DOWN" then
		Select((selected - 1 + (key == "UP" and -1 or 1)) % #rows + 1)
		Draw()
	elseif isRepeat then
		return
	elseif key == "LEFT" then
		Change(selected, -1)
	elseif key == "RIGHT" then
		Change(selected, 1)
	elseif key == "A" then
		Press()
	elseif key == "LB" then
		ShowSection((section - 2) % #SECTIONS + 1)
	elseif key == "RB" then
		ShowSection(section % #SECTIONS + 1)
	elseif key == "LT" or key == "RT" then -- the first row of the page before or after. With one page they do nothing
		local fit, top = PageOf(selected)
		local pages = math.ceil(#rows / fit)
		if pages > 1 then
			Select((top / fit + (key == "LT" and -1 or 1)) % pages * fit + 1)
			Draw()
		end
	elseif key == "B" or key == "MENU" or key == "LS" then
		self:Close()
	end
end

-- The window for the options without a mailbox. The game plays no part in it, so it can't block anything.
local function Alone()
	local window = CreateFrame("Frame", "ForpostOptionsFrame", UIParent)
	window:Hide()
	window:SetSize(756, 532)
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	table.insert(UISpecialFrames, "ForpostOptionsFrame") -- Esc closes it
	ns.Skin:Dress(window)

	local top = CreateFrame("Frame", nil, window) -- drag handle
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetHeight(48)
	top:EnableMouse(true)
	top:RegisterForDrag("LeftButton")
	top:SetScript("OnDragStart", function() window:StartMoving() end)
	top:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
	local title = UI.Text(top, 24, "accent")
	title:SetPoint("LEFT", 16, -3)
	title:SetText("Forpost")
	local close = CreateFrame("Button", nil, top)
	close:SetSize(26, 26)
	close:SetPoint("TOPRIGHT", -8, -8)
	close.x = UI.Text(close, 20, "dim")
	close.x:SetPoint("CENTER")
	close.x:SetText("x")
	close:SetScript("OnEnter", function(self) self.x:SetThemeColor("text") end)
	close:SetScript("OnLeave", function(self) self.x:SetThemeColor("dim") end)
	close:SetScript("OnClick", function() window:Hide() end)

	window.slot = CreateFrame("Frame", nil, window)
	window.slot:SetPoint("TOPLEFT", 16, -52)
	window.slot:SetSize(724, 436)
	window.hints = CreateFrame("Frame", nil, window)
	window.hints:SetPoint("BOTTOMLEFT", 16, 6)
	window.hints:SetPoint("BOTTOMRIGHT", -16, 6)
	window.hints:SetHeight(32)

	function window:Place()
		self:SetScale(math.min(ns.db.scale, UIParent:GetWidth() / self:GetWidth(), UIParent:GetHeight() / self:GetHeight()))
	end
	window:HookScript("OnHide", function() Options:Close() end)
	-- In combat a window can't let single controller buttons through to the game, and you need them there.
	window:RegisterEvent("PLAYER_REGEN_DISABLED")
	window:SetScript("OnEvent", function(self) self:Hide() end)
	ns.Input:AttachOptions(window)
	Theme:Apply() -- colours for all of this
	return window
end

-- From the minimap, the addon list or a chat command: opens them wherever you are, or closes them.
function Options:Toggle()
	if not open and AxiosMoiraiShared:Toggle(ADDON) then
		return -- several of our addons run: they share one page
	elseif open then
		self:Close()
	elseif ns.window:IsShown() then
		ns.window:CloseOverlays()
		self:Open()
	elseif InCombatLockdown() then
		ns:Print("options can open when the fight is over.")
	else
		self:Open()
	end
end

-- key: the section to start in, or nil for the first one.
function Options:Open(key)
	if ns.window:IsShown() then
		slot = ns.window.optionsSlot
	else
		alone = alone or Alone()
		alone:Place()
		slot = alone.slot
		ns.Hints:Use(alone.hints)
	end
	if not root then
		Build()
	end
	root:SetParent(slot)
	root:SetAllPoints(slot)
	open = true
	if slot == ns.window.optionsSlot then
		slot:Show()
	else
		alone:Show()
	end
	ns.Input:Push(self)
	local start = 1
	for i, info in ipairs(SECTIONS) do
		if info.key == key then
			start = i
		end
	end
	ShowSection(start)
end

function Options:Close()
	if open then
		open = false
		ns.window.optionsSlot:Hide()
		if alone then
			alone:Hide()
		end
		ns.Input:Pop(self)
		ns.Hints:Use(ns.window.hints)
		ns.Hints:Reset()
	end
end

---------------------------------------------------------------------------------------------------------------
-- Questions
---------------------------------------------------------------------------------------------------------------

local Confirm = {}
ns.Confirm = Confirm

local question, box

-- question = { title, text, { key, label, onPick }, ..., close = "Cancel" }. B always closes without doing anything.
function Confirm:Ask(new)
	if not box then
		box = UI.Card(ns.window.confirmSlot, "bg", "accent")
		box:SetPoint("CENTER")
		box:EnableMouse(true)
		box.title = UI.Text(box, 20, "accent")
		box.title:SetPoint("TOP", 0, -24)
		box.text = UI.Text(box, 16, "text")
		box.text:SetPoint("TOP", box.title, "BOTTOM", 0, -16)
	end
	question = new
	local width = math.min(440, ns.window.confirmSlot:GetWidth() - 8)
	box:SetSize(width, width < 440 and 190 or 170)
	box.title:SetWidth(width - 30)
	box.text:SetWidth(width - 30)
	box.title:SetText(new.title)
	box.text:SetText(new.text)
	ns.window.confirmSlot:Show()
	ns.Input:Push(self)
	local hints = {}
	for _, choice in ipairs(new) do
		hints[#hints + 1] = { choice[1], choice[2] }
	end
	hints[#hints + 1] = { "B", new.close or "Cancel" }
	ns.Hints:Set(hints)
end

function Confirm:OnButton(key, isRepeat)
	if isRepeat then
		return
	end
	if key == "B" then
		self:Close()
		return
	end
	for _, choice in ipairs(question) do
		if choice[1] == key then
			self:Close()
			choice[3]()
			return
		end
	end
end

function Confirm:Close()
	if question then
		question = nil
		ns.window.confirmSlot:Hide()
		ns.Input:Pop(self)
		ns.Hints:Reset()
	end
end
