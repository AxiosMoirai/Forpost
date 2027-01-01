-- Pieces the tabs share: a button that can hold the focus, and items that flow over pages as tiles, as a list or as names.
local ADDON, ns = ...

local UI, Theme, Layout = ns.UI, ns.Theme, ns.Layout

local Kit = {}
ns.Kit = Kit

-- A focus ring around `frame`. Show and hide it with SetShown.
function Kit.Ring(frame, thickness, out)
	local ring = CreateFrame("Frame", nil, frame)
	ring:SetPoint("TOPLEFT", -(out or 2), out or 2)
	ring:SetPoint("BOTTOMRIGHT", out or 2, -(out or 2))
	UI.Outline(ring, thickness or 2, "focus", "OVERLAY")
	ring:Hide()
	ns.window:HideWhenCovered(ring)
	return ring
end

-- A box to type in. done(self) runs on Enter.
function Kit.TextBox(parent, height, most, lines, done, changed)
	local frame = UI.Panel(parent, "panel", "border", "Button")
	frame:SetHeight(height)
	local edit = CreateFrame("EditBox", nil, frame)
	edit:SetPoint("TOPLEFT", 12, lines and -10 or 0)
	edit:SetPoint("BOTTOMRIGHT", -12, lines and 10 or 0)
	edit:SetFont(STANDARD_TEXT_FONT, 17, "")
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(most)
	edit:SetMultiLine(lines or false)
	Theme:Paint(edit, function(region) region:SetTextColor(Theme:Get("text")) end)
	frame.hint = UI.Text(frame, 16, "dim")
	frame.hint:SetPoint("TOPLEFT", 12, lines and -10 or -(height - 19) / 2)
	frame.ring = Kit.Ring(frame, 2, 2)
	edit:SetScript("OnTextChanged", function(self, byUser)
		frame.hint:SetShown(self:GetText() == "")
		if byUser then
			changed(self:GetText())
		end
	end)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	if done then
		edit:SetScript("OnEnterPressed", function(self)
			self:ClearFocus()
			done()
		end)
	end
	edit:SetScript("OnEditFocusLost", function() ns.Hints:Refresh() end)
	edit:SetScript("OnEditFocusGained", function() ns.Hints:Refresh() end)
	frame:SetScript("OnClick", function() edit:SetFocus() end)
	frame.edit = edit
	-- Text from the on-screen keyboard.
	function frame:Type(text)
		self:Set(text)
		changed(text)
	end
	-- Only when it differs: setting a text moves the cursor to its end.
	function frame:Set(text)
		if edit:GetText() ~= text then
			edit:SetText(text)
		end
		self.hint:SetShown(text == "")
	end
	return frame
end

-- How things flow: width and height of one, room for a row, columns, and the grid that groups start on.
Kit.SHAPES = {
	grid = { name = "grid", width = 54, height = 54, row = 78, columns = 8, snap = 2 },
	list = { name = "list", width = 264, height = 42, row = 46, columns = 2, snap = 1 },
	attached = { name = "grid", width = 54, height = 54, row = 78, columns = 11, snap = 1 },
	names = { name = "names", width = 174, height = 34, row = 38, columns = 3, snap = 1 },
}

-- parent: the frame to fill. on.look(item) returns what to draw:
--   { icon, count, quality, name, color, note, value, valueColor, left, leftColor, mark, dim, tick }
-- on.focus(item) when the focus moves, on.activate(item, button) on a click.
function Kit.Flow(parent, on)
	local flow = { pages = {}, slots = {}, page = 1, active = false, shape = Kit.SHAPES.list }
	local tiles, headers = {}, {}

	flow.note = UI.PageText(parent, 14)
	flow.note:SetPoint("TOPRIGHT", -6, -4)
	flow.empty = UI.Text(parent, 18, "dim")
	flow.empty:SetPoint("CENTER")
	flow.empty:SetWidth(460)

	local function Tile(i)
		local tile = tiles[i]
		if tile then
			return tile
		end
		tile = CreateFrame("Button", nil, parent)
		tile:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		UI.Fill(tile, "panel")
		tile.rim = UI.Outline(tile, 2, "border", "OVERLAY")
		tile.icon = tile:CreateTexture(nil, "ARTWORK")
		tile.icon:SetPoint("LEFT", 2, 0)
		tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		tile.glow = tile:CreateTexture(nil, "ARTWORK")
		tile.glow:SetPoint("TOPLEFT", 2, -2)
		tile.glow:SetPoint("BOTTOMRIGHT", -2, 2)
		Theme:Paint(tile.glow, function(region)
			local r, g, b = Theme:Get("accent")
			region:SetColorTexture(r, g, b, 0.20)
		end)
		tile.count = tile:CreateFontString(nil, "OVERLAY")
		tile.count:SetFont(STANDARD_TEXT_FONT, 15, "OUTLINE")
		tile.count:SetPoint("BOTTOMRIGHT", tile.icon, -2, 2)
		tile.mark = CreateFrame("Frame", nil, tile) -- over the picture: a tick, or a word such as "Next"
		tile.mark:SetPoint("TOPLEFT", tile.icon, 1, -1)
		tile.mark.back = tile.mark:CreateTexture(nil, "ARTWORK")
		tile.mark.back:SetAllPoints()
		Theme:Paint(tile.mark.back, function(region) region:SetColorTexture(Theme:Get("accent")) end)
		tile.mark.text = UI.Text(tile.mark, 12, "bg")
		tile.mark.text:SetShadowColor(0, 0, 0, 0)
		tile.mark.text:SetPoint("CENTER")
		tile.name = UI.Text(tile, 15, "text")
		tile.left = UI.Text(tile, 12, "dim")
		tile.value = UI.Text(tile, 13, "text")
		for _, text in ipairs({ tile.name, tile.left }) do
			text:SetJustifyH("LEFT")
			text:SetWordWrap(false)
		end
		tile.ring = Kit.Ring(tile, 3, 3)
		tile:SetScript("OnEnter", function(self)
			-- Turning a page with the controller can slide a tile under a resting mouse; that is not a hover.
			if self.slot and not ns.Input:MouseIsResting() and (self.slot ~= flow.focus or not flow.active) then
				flow:Focus(self.slot)
			end
		end)
		tile:SetScript("OnClick", function(self, button)
			if self.slot then
				flow:Focus(self.slot)
				on.activate(self.slot.item, button)
			end
		end)
		tiles[i] = tile
		return tile
	end

	local function Color(text, color)
		if type(color) == "table" then
			text:SetTextColor(color.r, color.g, color.b)
		else
			text:SetThemeColor(color or "text")
		end
	end

	local function DrawTile(tile, slot)
		local shape, look = flow.shape, on.look(slot.item)
		local cell = flow.width / flow.columns
		local grid = shape.name == "grid"
		tile.slot = slot
		tile:SetSize(shape.width, shape.height)
		tile:ClearAllPoints()
		tile:SetPoint("TOPLEFT", slot.x + (cell - shape.width) / 2, -slot.y - (grid and 4 or 2))
		tile.icon:SetShown(look.icon ~= nil)
		tile.icon:SetSize(shape.height - 4, shape.height - 4)
		tile.icon:SetTexture(look.icon)
		tile.icon:SetDesaturated(look.dim and true or false)
		local light = look.dim and 0.55 or 1
		tile.icon:SetVertexColor(light, light, light)
		tile.glow:SetShown(look.tick and not grid or false)
		local quality = look.quality and look.quality ~= 1 and ITEM_QUALITY_COLORS[look.quality]
		for _, edge in ipairs(tile.rim) do
			if quality and not look.dim then
				edge:SetColorTexture(quality.r, quality.g, quality.b, 0.9)
			else
				local r, g, b = Theme:Get("border")
				edge:SetColorTexture(r, g, b, 0.6)
			end
		end
		tile.count:SetText(look.count and look.count ~= 1 and look.count or "")
		tile.mark:SetShown(look.mark ~= nil)
		if look.mark then
			tile.mark.text:SetText(look.mark)
			tile.mark:SetSize(tile.mark.text:GetStringWidth() + 8, 15)
		end
		tile.name:SetShown(not grid)
		tile.left:SetShown(not grid)
		tile.name:ClearAllPoints()
		tile.left:ClearAllPoints()
		tile.value:ClearAllPoints()
		tile.value:SetText(look.value or "")
		Color(tile.value, look.valueColor)
		if grid then
			tile.value:SetPoint("TOP", tile, "BOTTOM", 0, -4)
		else
			local from = look.icon and shape.height + 6 or 10
			local low = shape.name == "list"
			tile.value:SetPoint(low and "BOTTOMRIGHT" or "RIGHT", -8, low and 6 or 0)
			tile.name:SetPoint(low and "TOPLEFT" or "LEFT", from, low and -4 or 0)
			tile.name:SetWidth(shape.width - from - 8 - (low and 0 or tile.value:GetStringWidth() + 4))
			tile.name:SetText(look.name or "")
			Color(tile.name, look.color)
			tile.left:SetPoint("BOTTOMLEFT", from, 6)
			tile.left:SetWidth(math.max(20, shape.width - from - 14 - tile.value:GetStringWidth()))
			tile.left:SetText(look.left or "")
			Color(tile.left, look.leftColor or "dim")
		end
		tile.ring:SetShown(flow.active and slot == flow.focus)
		tile:Show()
	end

	local function Note(at, count)
		local page, extra = count > 1 and ("Page %d of %d"):format(at, count) or "", flow.extra or ""
		return page .. (page ~= "" and extra ~= "" and "   " or "") .. extra
	end

	function flow:Draw()
		local shown = 0
		for _, slot in ipairs(self.slots) do
			if slot.page == self.page then
				shown = shown + 1
				DrawTile(Tile(shown), slot)
			end
		end
		for i = shown + 1, #tiles do
			tiles[i]:Hide()
			tiles[i].slot = nil
		end
		UI.DrawHeadings(parent, headers, #self.slots > 0 and self.pages[self.page] and self.pages[self.page].headers or {})
		self.note:SetPages(self.page, #self.slots > 0 and #self.pages or 0, #self.slots > 0 and self.extra or "")
	end

	-- groups: { { name, items } }; items need a `key` that stays the same, so that the focus stays on its item or goes to
	-- the one that took its place. Until the player has been in here it is the first one. extra: words for the corner.
	function flow:Set(groups, shape, emptyText, extra)
		local old, place = self.focus and self.focus.item.key, self.focus and self.focus.n or 1
		if self.want then -- a tab says where the focus belongs in the new list
			old, place, self.want = self.want, 1, nil
		end
		self.shape, self.extra = Kit.SHAPES[shape], extra
		self.width, self.columns = parent:GetWidth(), self.shape.columns
		self.pages, self.slots = UI.Paginate(groups, {
			columns = self.columns, cellWidth = self.width / self.columns, height = parent:GetHeight(), snap = self.shape.snap, cellHeight = self.shape.row,
		}, function(count) return Note(count, count) end)
		self.focus = nil
		for _, slot in ipairs(self.slots) do
			if self.moved and slot.item.key == old then
				self.focus = slot
			end
		end
		self.focus = self.focus or self.slots[self.moved and math.min(place, #self.slots) or 1]
		self.page = self.focus and self.focus.page or 1
		self.empty:SetText(#self.slots == 0 and emptyText or "")
		if #self.slots == 0 then
			self.active = false
		end
		self:Draw()
	end

	function flow:Focus(slot)
		self.focus, self.page, self.active, self.moved = slot, slot.page, true, true
		self:Draw()
		on.focus(slot.item)
	end

	-- Back to the first one, for another category.
	function flow:Rewind()
		self.focus, self.moved = nil, false
	end

	function flow:SetActive(active)
		self.active = active and self.focus ~= nil
		self:Draw()
	end

	function flow:Item()
		return self.active and self.focus and self.focus.item or nil
	end

	-- The focused tile, for the docked tooltip.
	function flow:Owner()
		for _, tile in ipairs(tiles) do
			if self.focus and tile.slot == self.focus then
				return tile
			end
		end
	end

	-- Moves the focus. Returns "side" when it wants to leave at the left.
	function flow:Move(key)
		local target = self.focus and Layout.Move(self.pages, self.slots, self.focus, key)
		if target == "side" then
			return "side"
		elseif target then
			self:Focus(target)
		end
	end

	-- The right stick: headings and pages, see Layout.Jump.
	function flow:UsesStick()
		return Layout.HasJumps(self.pages, self.slots)
	end

	function flow:AddHints(list)
		Layout.AddJumpHints(list, self.pages, self.slots)
	end

	function flow:Jump(key)
		local target = self.focus and Layout.Jump(self.pages, self.slots, self.focus, key)
		if target then
			self:Focus(target)
		end
	end

	parent:EnableMouseWheel(true)
	parent:SetScript("OnMouseWheel", function(_, delta)
		local page = flow.pages[flow.page - delta]
		if page and page.lines[1] and page.lines[1][1] then
			flow:Focus(page.lines[1][1])
		end
	end)
	return flow
end
