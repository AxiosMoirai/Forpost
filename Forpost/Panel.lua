-- The panel on the right: a letter, the letter you are writing, or an item with the text of the game's own tooltip.
-- Whoever has the focus describes it as { key, icon, quality, name, sub, status, statusColor, lines, label, value,
-- valueColor, note }. A line is { left, right, left colour, right colour }.
local ADDON, ns = ...

local UI, Theme = ns.UI, ns.Theme

local Panel = {}
ns.Panel = Panel
Panel.WIDTH = 264

local PAD = 14
local SCROLL_WAIT, SCROLL_SPEED = 2.5, 14 -- seconds before long text starts to move, and units per second
local LINE = Enum.TooltipDataLineType

local frame, lines, shown
local offset, wait, overflow = 0, 0, 0

local function Build()
	frame = UI.Card(ns.window, "panel", "border")
	frame:SetWidth(Panel.WIDTH)

	frame.iconBack = CreateFrame("Frame", nil, frame)
	frame.iconBack:SetSize(52, 52)
	frame.iconBack:SetPoint("TOPLEFT", PAD, -PAD)
	frame.iconRim = UI.Outline(frame.iconBack, 2, "border", "OVERLAY")
	frame.icon = frame.iconBack:CreateTexture(nil, "ARTWORK")
	frame.icon:SetPoint("TOPLEFT", 2, -2)
	frame.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	frame.name = UI.Text(frame, 17, "text")
	frame.name:SetPoint("TOPLEFT", PAD + 62, -PAD)
	frame.name:SetWidth(Panel.WIDTH - PAD * 2 - 62)
	frame.name:SetJustifyH("LEFT")
	frame.name:SetMaxLines(2)
	frame.sub = UI.Text(frame, 13, "dim")
	frame.sub:SetPoint("TOPLEFT", frame.name, "BOTTOMLEFT", 0, -4)
	frame.sub:SetWidth(Panel.WIDTH - PAD * 2 - 62)
	frame.sub:SetJustifyH("LEFT")

	frame.status = UI.Text(frame, 14, "good")
	frame.status:SetPoint("TOPLEFT", PAD, -92)

	-- The description. Anything taller than this area scrolls by itself, or with the mouse wheel.
	frame.scroll = CreateFrame("ScrollFrame", nil, frame)
	frame.scroll:SetPoint("TOPLEFT", PAD, -118)
	frame.scroll:SetPoint("BOTTOMRIGHT", -PAD, 92)
	frame.body = CreateFrame("Frame", nil, frame.scroll)
	frame.body:SetSize(Panel.WIDTH - PAD * 2, 10)
	frame.scroll:SetScrollChild(frame.body)
	lines = {}

	frame.rule = frame:CreateTexture(nil, "ARTWORK")
	frame.rule:SetPoint("BOTTOMLEFT", PAD, 84)
	frame.rule:SetPoint("BOTTOMRIGHT", -PAD, 84)
	frame.rule:SetHeight(1)
	Theme:Paint(frame.rule, function(region)
		local r, g, b = Theme:Get("border")
		region:SetColorTexture(r, g, b, 0.5)
	end)
	frame.label = UI.Text(frame, 13, "dim")
	frame.label:SetPoint("BOTTOMLEFT", PAD, 62)
	frame.value = UI.Text(frame, 20, "text")
	frame.value:SetPoint("BOTTOMLEFT", PAD, 34)
	frame.note = UI.Text(frame, 13, "dim")
	frame.note:SetPoint("BOTTOMLEFT", PAD, 12)

	frame.empty = UI.Text(frame, 15, "dim")
	frame.empty:SetPoint("CENTER")
	frame.empty:SetWidth(Panel.WIDTH - PAD * 4)
	frame.empty:SetText("")

	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function(_, delta)
		offset, wait = math.max(0, math.min(overflow, offset - delta * 30)), SCROLL_WAIT * 3
		frame.scroll:SetVerticalScroll(offset)
	end)
	-- A controller has no wheel to spare, so long text waits, moves down slowly, waits, and starts again.
	frame:SetScript("OnUpdate", function(_, elapsed)
		if overflow <= 0 then
			return
		end
		if wait > 0 then
			wait = wait - elapsed
		elseif offset >= overflow then
			offset, wait = 0, SCROLL_WAIT
		else
			offset = math.min(overflow, offset + elapsed * SCROLL_SPEED)
			if offset >= overflow then
				wait = SCROLL_WAIT
			end
		end
		frame.scroll:SetVerticalScroll(offset)
	end)
end

local function TooltipData(item)
	local info = C_TooltipInfo
	if item.source == "letter" then
		return info.GetInboxItem(item.index, item.attach)
	elseif item.source == "bag" then
		return info.GetBagItem(item.bag, item.slot)
	elseif item.link then
		return info.GetHyperlink(item.link)
	end
end

-- Lines the panel shows elsewhere: the name on top, the price at the bottom.
local SKIP = { [LINE.ItemName] = true, [LINE.SellPrice] = true, [LINE.Separator] = true }

-- { left, right, leftColor, rightColor } for every line worth showing.
local function Description(item)
	local data = TooltipData(item)
	local list = {}
	for i, line in ipairs(data and data.lines or {}) do
		if i > 1 and not SKIP[line.type] then
			list[#list + 1] = { line.leftText, line.rightText, line.leftColor, line.rightColor }
		end
	end
	return list, data and data.dataInstanceID
end

---------------------------------------------------------------------------------------------------------------
-- Comparison with what is worn
---------------------------------------------------------------------------------------------------------------

local SLOTS = {
	INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
	INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
	INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 },
	INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
	INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

-- The slots an item could go in that hold something to compare it with. Empty for things you can't wear.
function Panel:WornSlots(item)
	local list = {}
	if item.link and item.source ~= "equipped" then
		local _, _, _, equipLoc = C_Item.GetItemInfoInstant(item.link)
		for _, slot in ipairs(SLOTS[equipLoc] or {}) do
			local worn = GetInventoryItemLink("player", slot)
			-- A one-handed weapon does not compare with a shield in the other hand.
			local shield = worn and equipLoc == "INVTYPE_WEAPON" and select(6, C_Item.GetItemInfoInstant(worn)) ~= 2
			if worn and not shield then
				list[#list + 1] = slot
			end
		end
	end
	return list
end

local function Round(n)
	return math.floor(n * 10 + 0.5) / 10
end

local function Compare(item, list)
	for _, slot in ipairs(Panel:WornSlots(item)) do
		local worn = GetInventoryItemLink("player", slot)
		if worn then
			local name, _, quality = C_Item.GetItemInfo(worn)
			list[#list + 1] = { "" }
			list[#list + 1] = { "Compared with", nil, "accent" }
			list[#list + 1] = { name or "...", nil, ITEM_QUALITY_COLORS[quality or 1] }
			local changes = {}
			local mine, theirs = C_Item.GetItemStats(item.link) or {}, C_Item.GetItemStats(worn) or {}
			local delta = {}
			for stat, amount in pairs(mine) do
				delta[stat] = amount - (theirs[stat] or 0)
			end
			for stat, amount in pairs(theirs) do
				delta[stat] = delta[stat] or -amount
			end
			for stat, amount in pairs(delta) do
				local label = _G[stat]
				if type(label) == "string" and Round(amount) ~= 0 then
					changes[#changes + 1] = { label, Round(amount) }
				end
			end
			table.sort(changes, function(a, b) return a[1] < b[1] end)
			for _, change in ipairs(changes) do
				list[#list + 1] = { change[1], ("%+g"):format(change[2]), "text", change[2] > 0 and "good" or "bad" }
			end
			if #changes == 0 then
				list[#list + 1] = { "No change in stats", nil, "dim" }
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------------------

local function SetColor(text, color)
	if type(color) == "table" and color.r then
		text:SetTextColor(color.r, color.g, color.b)
	else
		text:SetTextColor(Theme:Get(type(color) == "string" and color or "text"))
	end
end

local function DrawLines(list)
	local width, y = Panel.WIDTH - PAD * 2, 0
	for i, info in ipairs(list) do
		local line = lines[i]
		if not line then
			line = { left = UI.Text(frame.body, 14, "text"), right = UI.Text(frame.body, 14, "text") }
			line.left:SetJustifyH("LEFT")
			lines[i] = line
		end
		local left, right = info[1] or "", info[2] or ""
		line.right:SetText(right)
		line.left:SetWidth(right ~= "" and math.max(60, width - line.right:GetStringWidth() - 8) or width)
		line.left:SetText(left)
		SetColor(line.left, info[3])
		SetColor(line.right, info[4] or info[3])
		line.left:ClearAllPoints()
		line.left:SetPoint("TOPLEFT", 0, -y)
		line.right:ClearAllPoints()
		line.right:SetPoint("TOPRIGHT", 0, -y)
		line.left:Show()
		line.right:Show()
		y = y + (left:match("^%s*$") and 8 or line.left:GetStringHeight() + 3)
	end
	for i = #list + 1, #lines do
		lines[i].left:Hide()
		lines[i].right:Hide()
	end
	frame.body:SetHeight(math.max(y, 1))
	overflow = math.max(0, y - frame.scroll:GetHeight())
end

-- What the panel says about an item. more: anything to add or to put in the place of the usual.
function Panel.AboutItem(item, more)
	local kind, level = ns.Items.Kind(item)
	local lines, id = Description(item)
	Compare(item, lines)
	local info = {
		key = item.key or item.link, icon = item.icon, quality = item.quality, count = item.count,
		name = item.name .. ((item.count or 1) > 1 and "  x" .. item.count or ""), color = item.quality and ITEM_QUALITY_COLORS[item.quality],
		sub = level and kind .. "\nItem level " .. level or kind, status = item.isUsable == false and "You can't use this" or "",
		statusColor = "bad", lines = lines, waitingFor = id,
	}
	for key, value in pairs(more or {}) do
		info[key] = value
	end
	return info
end

-- A line for each item: its picture, how many, and its name.
-- Stacks of the same item share a line.
function Panel.ItemLines(items, lines)
	lines = lines or {}
	local list, by = {}, {}
	for _, item in ipairs(items) do
		local first = item.itemID and by[item.itemID]
		if first then
			first.count = first.count + (item.count or 1)
		else
			first = { name = item.name, icon = item.icon, quality = item.quality, count = item.count or 1 }
			list[#list + 1] = first
			by[item.itemID or first] = first
		end
	end
	for _, item in ipairs(list) do
		lines[#lines + 1] = { ("|T%s:18:18:0:0:64:64:5:59:5:59|t  %s"):format(tostring(item.icon or ns.Items.UNKNOWN_ICON), item.name),
			(item.count or 1) > 1 and "x" .. item.count or nil, item.quality and ITEM_QUALITY_COLORS[item.quality] or "text", "text" }
	end
	return lines
end

-- info as above, or a text to show when there is nothing to describe.
function Panel:Set(info)
	if not frame then
		return
	end
	local words = type(info) == "string" and info or ""
	info = type(info) == "table" and info or nil
	local same = info and shown and info.key ~= nil and info.key == shown.key
	shown = info
	for _, region in ipairs({ frame.iconBack, frame.name, frame.sub, frame.status, frame.scroll, frame.rule, frame.label, frame.value, frame.note }) do
		region:SetShown(info ~= nil)
	end
	frame.empty:SetText(words)
	self.waitingFor = info and info.waitingFor or nil
	if not info then
		overflow = 0
		return
	end
	frame.icon:SetTexture(info.icon or ns.Items.UNKNOWN_ICON)
	local quality = info.quality and info.quality ~= 1 and ITEM_QUALITY_COLORS[info.quality]
	for _, edge in ipairs(frame.iconRim) do
		if quality then
			edge:SetColorTexture(quality.r, quality.g, quality.b, 0.9)
		else
			edge:SetColorTexture(Theme:Get("border"))
		end
	end
	frame.name:SetText(info.name or "")
	SetColor(frame.name, info.color or "text")
	frame.sub:SetText(info.sub or "")
	frame.status:SetText(info.status or "")
	frame.status:SetThemeColor(info.statusColor or "dim")
	DrawLines(info.lines or {})
	if not same then
		offset, wait = 0, SCROLL_WAIT
	end
	offset = math.min(offset, overflow)
	frame.scroll:SetVerticalScroll(offset)
	frame.label:SetText(info.label or "")
	frame.value:SetText(info.value or "")
	frame.value:SetThemeColor(info.valueColor or "text")
	frame.note:SetText(info.note or "")
end

-- The Options cover it, and its corners would stick out behind them.
function Panel:SetCovered(covered)
	if frame then
		frame:SetAlpha(covered and 0 or 1)
	end
end

function Panel:Place(x, y, height)
	if not frame then
		Build()
	end
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", ns.window, "TOPLEFT", x, -y)
	frame:SetHeight(height)
end
