-- The mail window: tabs on top, a column on the left, what it holds in the middle, details on the right, and button hints
-- along the bottom. The tabs themselves are in Modules; ns:AddTab describes one.
local ADDON, ns = ...

local UI, Theme, Kit = ns.UI, ns.Theme, ns.Kit

local WIDTH, HEIGHT = 1032, 580
local MARGIN, SIDE_WIDTH = 16, 172
local AREA_X, AREA_Y, AREA_WIDTH = 204, 98, 536
local BODY = 436 -- height between the tabs and the hints
local PANEL_X = 756
local ROW = 32 -- rows of the column

local window = CreateFrame("Frame", "ForpostFrame", UIParent)
ns.window = window
window:Hide()
window:SetSize(WIDTH, HEIGHT)
window:SetFrameStrata("HIGH") -- below the game's own questions, which are on DIALOG
window:SetToplevel(true)
window:EnableMouse(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
table.insert(UISpecialFrames, "ForpostFrame") -- Esc closes it

local TABS = {}
local tab -- the open one
local category -- key of the open row in the column
local zone = "side" -- what the D-pad moves in: "side" or "main"
local side, sideRow = {}, 1
local rows = {}
local dirty

---------------------------------------------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------------------------------------------

ns.Skin:Dress(window) -- background, shade and frame

local top = CreateFrame("Frame", nil, window) -- drag handle
top:SetPoint("TOPLEFT")
top:SetPoint("TOPRIGHT")
top:SetHeight(50)
top:EnableMouse(true)
top:RegisterForDrag("LeftButton")
top:SetScript("OnDragStart", function() window:StartMoving() end)
top:SetScript("OnDragStop", function()
	window:StopMovingOrSizing()
	local point, _, relativePoint, x, y = window:GetPoint(1)
	ns.db.point = { point, relativePoint, x, y }
	ns.Bags.dragged = true
	ns:Fire("LAYOUT_CHANGED")
end)

local title = UI.Text(top, 24, "accent")
title:SetPoint("LEFT", MARGIN, -3)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)

local close = CreateFrame("Button", nil, top)
close:SetSize(26, 26)
close:SetPoint("TOPRIGHT", -8, -8)
close.x = UI.Text(close, 20, "dim")
close.x:SetPoint("CENTER")
close.x:SetText("x")
close:SetScript("OnEnter", function(self) self.x:SetThemeColor("text") end)
close:SetScript("OnLeave", function(self) self.x:SetThemeColor("dim") end)
close:SetScript("OnClick", function() window:Hide() end)

local money = UI.Text(top, 17, "text")
money:SetPoint("RIGHT", -44, -3)

local function Rule(y)
	local line = window:CreateTexture(nil, "BORDER")
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", MARGIN, -y)
	line:SetPoint("TOPRIGHT", -MARGIN, -y)
	Theme:Paint(line, function(region)
		local r, g, b = Theme:Get("border")
		region:SetColorTexture(r, g, b, 0.45)
	end)
end
Rule(90)
Rule(540)

local leftGlyph, rightGlyph = UI.Glyph(window, 24, "LT"), UI.Glyph(window, 24, "RT")

local function TabButton(info)
	local button = CreateFrame("Button", nil, window)
	button:SetSize(104, 32)
	button.text = UI.Text(button, 17, "dim")
	button.text:SetPoint("CENTER")
	button.text:SetText(info.name)
	button.line = button:CreateTexture(nil, "ARTWORK")
	button.line:SetPoint("BOTTOMLEFT", 8, 0)
	button.line:SetPoint("BOTTOMRIGHT", -8, 0)
	button.line:SetHeight(3)
	Theme:Paint(button.line, function(region) region:SetColorTexture(Theme:Get("accent")) end)
	button:SetScript("OnClick", function() window:SetTab(info.key) end)
	return button
end

local function PlaceTabs()
	table.sort(TABS, function(a, b) return a.order < b.order end)
	leftGlyph:SetPoint("TOPLEFT", MARGIN, -56)
	local count = 0
	for _, info in ipairs(TABS) do
		info.button = info.button or TabButton(info)
		local on = not info.when or info.when()
		info.button:SetShown(on)
		if on then
			info.button:SetPoint("TOPLEFT", MARGIN + 30 + count * 108, -52)
			count = count + 1
		end
	end
	rightGlyph:SetPoint("TOPLEFT", MARGIN + 36 + count * 108, -56)
end

-- A tab: {
--   key, name, order, when() optional: whether it is there
--   Side(self)            rows of the column: { key, name, note, icon } for a category, with `action` for a button at the bottom
--   Fill(self, key, flow) puts the category's items in the flow; or returns a page of its own: a frame with Focus(on),
--                         OnButton(key, isRepeat) and Hints(); with a `flow` in it, also Typing()
--   Notes(self, rows)      optional: brings the notes in the column up to date
--   Look(self, item)      how an item is drawn, see Kit.Flow
--   About(self, item, row)   what the panel says, see Panel.lua: about the item, or about the row of the column
--   Press(self, key, item, row)   A, X or Y. row is the row of the column while the focus is there
--   Hints(self, item, row)
--   Open(self, more), Start(self, more), Close(self)   optional; Start runs once the tab is drawn
-- }
function ns:AddTab(info)
	TABS[#TABS + 1] = info
	PlaceTabs()
end

local area = CreateFrame("Frame", nil, window)
area:SetPoint("TOPLEFT", AREA_X, -AREA_Y)
area:SetSize(AREA_WIDTH, BODY)

-- The outline of the focused item sticks out a little, so it would show beside whatever covers the items.
local outlines = {}
function window:HideWhenCovered(outline)
	outlines[#outlines + 1] = outline
end

local function CoverChanged()
	local covered = window.letterSlot:IsShown() or window.optionsSlot:IsShown() or window.confirmSlot:IsShown()
	ns.Panel:SetCovered(window.optionsSlot:IsShown())
	for _, outline in ipairs(outlines) do
		outline:SetAlpha((covered and not outline.above) and 0 or 1)
	end
end

local function Overlay(cover, level)
	local frame = CreateFrame("Frame", nil, window)
	frame:SetPoint("TOPLEFT", MARGIN, -AREA_Y)
	frame:SetFrameLevel(window:GetFrameLevel() + level)
	local back = frame:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	Theme:Paint(back, function(region)
		local r, g, b = Theme:Get("bg")
		region:SetColorTexture(r, g, b, cover)
	end)
	frame:EnableMouse(true) -- so what is underneath does not react
	frame:Hide()
	frame:SetScript("OnShow", CoverChanged)
	frame:SetScript("OnHide", CoverChanged)
	return frame
end
window.letterSlot = Overlay(1, 40) -- an open letter; the panel stays beside it
window.letterSlot:SetSize(PANEL_X - MARGIN * 2, BODY)
window.optionsSlot = Overlay(1, 60)
window.optionsSlot:SetSize(WIDTH - MARGIN * 2, BODY)
window.confirmSlot = Overlay(0.7, 80)
window.confirmSlot:SetSize(WIDTH - MARGIN * 2, BODY)
window:HookScript("OnShow", CoverChanged) -- what closes together with the window is not told that it hid

ns.Hints.bar = CreateFrame("Frame", nil, window)
window.hints = ns.Hints.bar
window.hints:SetPoint("BOTTOMLEFT", MARGIN, 4)
window.hints:SetPoint("BOTTOMRIGHT", -MARGIN, 4)
window.hints:SetHeight(32)
window.hints.lines = 1

---------------------------------------------------------------------------------------------------------------
-- Focus
---------------------------------------------------------------------------------------------------------------

local flow, page -- what shows in the middle: `page` if the category has one of its own
local function Focused()
	return zone == "main" and not page and flow:Item() or nil
end

function window:Focused() -- for the tests
	return Focused()
end

local function Row()
	return zone == "side" and side[sideRow] or nil
end

-- The item that the panel and the tooltips are about: one in the open letter, or the focused one.
local function Subject()
	if ns.Letter and ns.Letter:IsOpen() then
		return ns.Letter:Item()
	end
	local item = Focused()
	return item and (item.source == "bag" or item.link and item) and item or nil
end

local comparing -- true or false once the right stick button was pressed, until the mailbox closes; nil: as in Options

local function Shown()
	if comparing == nil then
		return ns.db.compare
	end
	return comparing
end

function window:ForgetCompare()
	comparing = nil
end

local function CanCompare()
	local item = Subject()
	return item and ns.Panel:WornSlots(item)[1] ~= nil
end

-- The panel describes a letter's items. In your bags it is about the letter you write, so there the item gets a tooltip.
local function ShowTooltip()
	local item = Subject()
	local owner = item and (ns.Letter:IsOpen() and ns.Letter:Owner() or not ns.Letter:IsOpen() and flow:Owner())
	local on = Shown() or IsShiftKeyDown()
	if not owner or ns.window.optionsSlot:IsShown() then
		ForpostTooltipDock:Hide()
	elseif item.source == "bag" then
		window:PlaceTooltip()
		ForpostTooltipDock:ShowBagItem(owner, item.bag, item.slot)
	else
		local slots = on and ns.Panel:WornSlots(item) or {}
		if not slots[1] or not ForpostTooltipDock:ShowWorn(owner, slots[1], slots[2]) then
			ForpostTooltipDock:Hide()
		end
	end
end

function window:Describe()
	if ns.Letter:IsOpen() then
		ns.Panel:Set(ns.Letter:About())
	else
		ns.Panel:Set(tab:About(Focused(), Row() or side[sideRow]))
	end
	ShowTooltip()
	ns.Hints:Refresh()
end

flow = Kit.Flow(area, {
	look = function(item) return tab:Look(item) end,
	focus = function()
		zone = "main"
		window:DrawSide()
		window:Describe()
	end,
	activate = function(item, button)
		window:OnButton(button == "RightButton" and "X" or "A", false)
	end,
})

---------------------------------------------------------------------------------------------------------------
-- The column
---------------------------------------------------------------------------------------------------------------

local function RowButton(i)
	local row = rows[i]
	if row then
		return row
	end
	row = CreateFrame("Button", nil, window)
	row:SetSize(SIDE_WIDTH, ROW)
	UI.Fill(row, "panel")
	UI.Outline(row, 1, "border")
	row.glow = row:CreateTexture(nil, "ARTWORK")
	row.glow:SetAllPoints()
	Theme:Paint(row.glow, function(region)
		local r, g, b = Theme:Get("accent")
		region:SetColorTexture(r, g, b, 0.22)
	end)
	row.focus = CreateFrame("Frame", nil, row)
	row.focus:SetAllPoints()
	UI.Outline(row.focus, 2, "focus", "OVERLAY")
	row.icon = row:CreateTexture(nil, "OVERLAY")
	row.icon:SetSize(20, 20)
	row.icon:SetPoint("LEFT", 8, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.name = UI.Text(row, 16, "text")
	row.name:SetPoint("LEFT", 36, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.note = UI.Text(row, 14, "dim")
	row.note:SetPoint("RIGHT", -10, 0)
	row.note:SetJustifyH("RIGHT")
	row.note:SetWordWrap(false)
	row:SetScript("OnClick", function() window:ActivateSide(i) end)
	rows[i] = row
	return row
end

function window:DrawSide()
	if tab.Notes then
		tab:Notes(side)
	end
	local last = AREA_Y + BODY
	for i, info in ipairs(side) do
		local row = RowButton(i)
		row:ClearAllPoints()
		if info.action then
			row:SetPoint("BOTTOMLEFT", window, "TOPLEFT", MARGIN, -last + (#side - i) * (ROW + 4))
		else
			row:SetPoint("TOPLEFT", MARGIN, -AREA_Y - (i - 1) * (ROW + 1))
		end
		row.icon:SetTexture(info.icon)
		row.note:SetWidth(0)
		row.note:SetText(info.note or "")
		row.name:SetWidth(0)
		row.name:SetText(info.name)
		local name = math.min(row.name:GetStringWidth() + 2, SIDE_WIDTH - 46)
		if info.box then -- a character's name can be long, and its note is a short number
			name = math.min(name, SIDE_WIDTH - 56 - row.note:GetStringWidth())
		end
		row.name:SetWidth(name)
		-- Other rows always show their name whole; a long note is cut instead.
		row.note:SetWidth(math.max(1, math.min(row.note:GetStringWidth() + 1, SIDE_WIDTH - 54 - name)))
		local here = zone == "side" and i == sideRow
		row.glow:SetShown(info.key == category)
		row.focus:SetShown(here)
		row.name:SetThemeColor((info.key == category or here) and "accent" or "text")
		row:Show()
	end
	for i = #side + 1, #rows do
		rows[i]:Hide()
	end
end

local function FillMain()
	local own = tab:Fill(category, flow)
	if page and page ~= own then
		page:Hide()
	end
	page = own
	area:SetShown(not page)
	if page then
		page:SetParent(window)
		page:ClearAllPoints()
		page:SetPoint("TOPLEFT", AREA_X, -AREA_Y)
		page:SetSize(AREA_WIDTH, BODY)
		page:Show()
		page:Focus(zone == "main")
	else
		flow:SetActive(zone == "main")
		if zone == "main" and not flow.active then
			zone = "side"
		end
	end
end

-- Draws again with the focus on the item with this key.
function window:FocusOn(key)
	flow.want, flow.moved = key, true
	self:Refresh()
end

-- A page of a tab took the focus itself, because of the mouse.
function window:Entered()
	if zone ~= "main" then
		zone = "main"
		self:DrawSide()
	end
end

local function FocusSide(i)
	zone, sideRow = "side", i
	if not side[i].action and side[i].key ~= category then
		category = side[i].key
		flow:Rewind()
		flow.page = 1
	end
	FillMain()
	window:DrawSide()
	window:Describe()
end

local function EnterMain()
	if side[sideRow].action then -- from a button the way right leads to the category that shows
		for i, info in ipairs(side) do
			sideRow = info.key == category and i or sideRow
		end
	end
	if page then
		zone = "main"
		page:Focus(true)
		window:DrawSide()
		window:Describe()
	elseif flow.focus then
		flow:Focus(flow.focus)
	end
end

function window:LeaveMain()
	for i, info in ipairs(side) do
		if info.key == category then
			FocusSide(i)
		end
	end
end

function window:ActivateSide(i)
	self:CloseOverlays()
	FocusSide(i)
	if side[i].action then
		side[i].action()
	else
		EnterMain()
	end
end

-- Another row, as if the player had gone there; into: with the focus in it.
function window:SetCategory(key, into)
	for i, info in ipairs(side) do
		if info.key == key then
			FocusSide(i)
			if into then
				EnterMain()
			end
		end
	end
end

local function StepCategory(step)
	local count, at = 0, 1
	for i, info in ipairs(side) do
		if not info.action then
			count = i
			at = info.key == category and i or at
		end
	end
	local into = zone == "main"
	FocusSide((at - 1 + step) % count + 1)
	if into then
		EnterMain()
	end
end

-- Rows every tab has at the bottom.
local function CommonRows(list)
	list[#list + 1] = { key = "game", name = "WoW window", action = function() ns:SetEnabled(false) end, verb = "Switch", icon = "Interface\\Icons\\INV_Misc_Book_09",
		about = "Goes to the game's own mail window. The Forpost button on it brings you back here." }
	list[#list + 1] = { key = "options", name = "Options", action = function() ns.Options:Open() end, verb = "Open", icon = "Interface\\Icons\\INV_Misc_Gear_01",
		about = "How this window looks and what it does." }
	return list
end

---------------------------------------------------------------------------------------------------------------
-- Everything again, with the focus where it was
---------------------------------------------------------------------------------------------------------------

local OpenTab

function window:Refresh()
	dirty = nil
	if not self:IsShown() and not self.opening then
		return -- a setting changed without a mailbox
	end
	PlaceTabs()
	if tab.when and not tab.when() then -- turned off in Options, which are open over it
		OpenTab(TABS[1].key)
	end
	for _, info in ipairs(TABS) do
		info.button.line:SetShown(info == tab)
		info.button.text:SetThemeColor(info == tab and "accent" or "dim")
	end
	money:SetText(UI.Money(GetMoney()))
	title:SetText("Mailbox")
	local old = side[sideRow] and side[sideRow].key
	side = CommonRows(tab:Side())
	local there
	for i, info in ipairs(side) do
		there = there or info.key == category
		sideRow = info.key == old and i or sideRow
	end
	if not there then
		category = side[1].key
	end
	sideRow = math.min(sideRow, #side)
	if side[sideRow].key ~= old then
		sideRow = 1
	end
	FillMain()
	self:DrawSide()
	if ns.Letter:IsOpen() then
		ns.Letter:Refresh()
	end
	if ns.window:IsShown() or self.opening then
		self:Describe()
	end
end

function window:CloseOverlays()
	ns.Keyboard:Close()
	ns.Letter:Close()
	ns.Options:Close()
	ns.Confirm:Close()
end

function OpenTab(key, more)
	if tab and tab.Close then
		tab:Close()
	end
	for _, info in ipairs(TABS) do
		if info.key == key then
			tab = info
		end
	end
	if page then
		page:Hide()
		page = nil
	end
	category, zone, sideRow, side = nil, "side", 1, {}
	flow:Rewind()
	if tab.Open then
		tab:Open(more)
	end
end

function window:SetTab(key, more)
	self:CloseOverlays()
	OpenTab(key, more)
	PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
	self:Refresh()
	if tab.Start then
		tab:Start(more)
	end
end

function window:Tab()
	return tab and tab.key
end

local function StepTab(step)
	for i, info in ipairs(TABS) do
		if info == tab then
			repeat
				i = (i - 1 + step) % #TABS + 1
			until not TABS[i].when or TABS[i].when()
			window:SetTab(TABS[i].key)
			return
		end
	end
end

-- Called by the events and by whoever changed something; many can come in one frame.
function window:Dirty()
	dirty = true
end

---------------------------------------------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------------------------------------------

function window:ToggleCompare()
	if CanCompare() then
		comparing = not Shown()
		self:PlaceTooltip()
		ShowTooltip()
		ns.Hints:Refresh()
	end
end

-- The list that the right stick moves through. Not while someone types.
local function Jumps()
	if not page then
		return flow
	end
	return page.flow and not page:Typing() and page.flow or nil
end

function window:UsesStick()
	local list = Jumps()
	return list ~= nil and list:UsesStick()
end

function window:OnButton(key, isRepeat)
	local item, row = Focused(), Row()
	if ns.Layout.JUMPS[key] then
		local list = Jumps()
		if list and list.focus then
			if zone == "side" then
				EnterMain()
			end
			if not (page and page.at == "box" and (key == "PREV" or key == "PREVPAGE")) then -- nothing is above the box
				list:Jump(key)
			end
		end
	elseif zone == "main" and page and page:OnButton(key, isRepeat) then
		return
	elseif key == "UP" or key == "DOWN" or key == "LEFT" or key == "RIGHT" then
		if zone == "side" then
			if key == "RIGHT" then
				if not isRepeat then EnterMain() end
			elseif key ~= "LEFT" then
				local i = sideRow + (key == "UP" and -1 or 1)
				if side[i] then FocusSide(i) end
			end
		elseif page or flow:Move(key) == "side" then
			if key == "LEFT" and not isRepeat then
				self:LeaveMain()
			end
		end
	elseif isRepeat then
		return
	elseif key == "MENU" then
		ns.Options:Open()
	elseif key == "VIEW" then
		ns.Bags:Switch()
	elseif key == "RS" then
		self:ToggleCompare()
	elseif key == "LS" then
		ns.Options:Open("filter")
	elseif key == "B" then
		if not (tab.Back and tab:Back()) then
			self:Hide()
		end
	elseif key == "LB" or key == "RB" then
		StepCategory(key == "LB" and -1 or 1)
	elseif key == "LT" or key == "RT" then
		StepTab(key == "LT" and -1 or 1)
	elseif key == "A" and row then
		self:ActivateSide(sideRow)
	else
		tab:Press(key, item, row or side[sideRow])
	end
end

-- Hints that belong to every screen, in the order of the controller: left side first.
function window:CommonHints(list, leave)
	if CanCompare() then
		list[#list + 1] = { "RS", Shown() and "Hide worn" or "Compare", shift = not Shown() }
	end
	if ns.Bags:CanSwitch() then
		list[#list + 1] = { "VIEW", "Bags" }
	end
	if leave == "Close" then
		list[#list + 1] = { "MENU", "Options" }
	end
	list[#list + 1] = { "B", leave }
	return list
end

ns.Hints.default = function()
	if ns.Bags:HasTurn() then
		return { { "VIEW", "Back to the mail" } }
	elseif ns.Letter:IsOpen() then
		return window:CommonHints(ns.Letter:Hints(), "Back")
	end
	local row, list = Row(), {}
	if zone == "main" and page then
		list = page:Hints()
	else
		if row then
			list[1] = { "A", row.verb or "Choose" }
		end
		for _, hint in ipairs(tab:Hints(Focused(), row or side[sideRow])) do
			list[#list + 1] = hint
		end
	end
	list[#list + 1] = { "LB", "" }
	list[#list + 1] = { "RB", tab.steps or "Category" }
	list[#list + 1] = { "LS", "View and sort", short = "Sort" }
	local jumps = Jumps()
	if jumps then
		jumps:AddHints(list)
	end
	return window:CommonHints(list, zone == "main" and page and page.leave or tab.Leave and tab:Leave() or "Close")
end

---------------------------------------------------------------------------------------------------------------
-- Life cycle
---------------------------------------------------------------------------------------------------------------

-- The chosen size, or the largest that still fits on this screen.
function window:FullScale()
	return math.min(ns.db.scale, UIParent:GetWidth() / self:GetWidth(), UIParent:GetHeight() / self:GetHeight())
end

function window:IsSimple() -- for Bags.lua: there is only one layout so far
	return false
end

function window:Place()
	local point = ns.db.point
	ns.Panel:Place(PANEL_X, AREA_Y, BODY)
	self:SetScale(self:FullScale())
	self:ClearAllPoints()
	if point then
		self:SetPoint(point[1], UIParent, point[2], point[3], point[4])
	else
		self:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
	end
	ns.Bags:MakeRoom()
	self:PlaceTooltip()
end

function window:PlaceTooltip()
	local spot, off, room = ns.Bags:TooltipSpot()
	ForpostTooltipDock:Attach(self, {
		side = spot, compare = Shown() or IsShiftKeyDown(), gap = 6 + ns.Skin:Reach(),
		insets = { left = spot == "LEFT" and off or 0, right = spot == "RIGHT" and off or 0 },
		limits = { left = spot == "LEFT" and room or nil, right = spot == "RIGHT" and room or nil },
	})
	ForpostTooltipDock:Refresh()
	ns:Fire("LAYOUT_CHANGED")
end

ns.Input:Attach(window)

local EVENTS = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "PLAYER_MONEY", "GET_ITEM_INFO_RECEIVED", "PLAYER_EQUIPMENT_CHANGED",
	"TOOLTIP_DATA_UPDATE", "MODIFIER_STATE_CHANGED", "FRIENDLIST_UPDATE", "GUILD_ROSTER_UPDATE" }

window:SetScript("OnEvent", function(_, event, id)
	-- Other addons load item data all the time; only what our own tiles wait for matters here.
	if event == "MODIFIER_STATE_CHANGED" then
		if not Shown() and (id == "LSHIFT" or id == "RSHIFT") then
			window:PlaceTooltip()
			ShowTooltip()
		end
	elseif event == "TOOLTIP_DATA_UPDATE" then
		dirty = dirty or id ~= nil and id == ns.Panel.waitingFor
	elseif event ~= "GET_ITEM_INFO_RECEIVED" or ns.Items.waiting[id] then
		dirty = true
	end
end)
-- However many changes are reported, after 20 drawings within a second it goes on slowly, four times a second.
local drawings, since, last = 0, 0, 0
local function MayDraw()
	local now = GetTime()
	if now - since > 1 then
		drawings, since = 0, now
	elseif drawings >= 20 and now - last < 0.25 then
		return false
	end
	drawings, last = drawings + 1, now
	return true
end

window:HookScript("OnUpdate", function(self, elapsed)
	ns.Bags:Watch(elapsed)
	if dirty and MayDraw() then
		ns:Timed("Drew the window", self.Refresh, self)
	end
end)
window:HookScript("OnShow", function(self)
	for _, event in ipairs(EVENTS) do
		self:RegisterEvent(event)
	end
	ns.Input:Push(self)
	ns.MailPartners:Cover(true)
	PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
	ns:Fire("WINDOW_SHOWN")
end)
window:HookScript("OnHide", function(self)
	self:UnregisterAllEvents()
	self:CloseOverlays()
	if tab and tab.Close then
		tab:Close()
	end
	tab = TABS[1]
	ns.Input:Pop(self)
	ns.MailPartners:Cover(false)
	ForpostTooltipDock:Hide()
	PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
	if not ns.failed and not ns.switching then -- else the game's window takes over this same visit
		CloseMail() -- ends the visit; harmless when the game did that first
	end
	ns:Fire("WINDOW_HIDDEN")
end)

for _, event in ipairs({ "LETTERS_CHANGED", "TAKING", "DRAFT_CHANGED", "SENT" }) do
	ns:On(event, function() window:Dirty() end)
end

ns:On("THEME_CHANGED", function()
	if window:IsShown() then
		window:Place() -- the frame may be wider now, and the tooltip docks beside it
		window:Refresh()
	end
end)

-- The bags have the controller now, or we have it back. Their tooltips and ours use the same frames.
ns:On("TURN_CHANGED", function()
	if window:IsShown() then
		if ns.Bags:HasTurn() then
			ForpostTooltipDock:Hide()
		else
			ShowTooltip()
		end
		ns.Hints:Refresh()
	end
end)

function window:Open()
	ns.Options:Close() -- they may be open on their own
	self.opening = true
	ns.Bags:Forget()
	comparing = nil
	OpenTab("inbox")
	self:Place()
	self:Refresh()
	self:Show()
	self.opening = nil
end
