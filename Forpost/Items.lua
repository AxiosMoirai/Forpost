-- What an item is, and what is in your bags.
local ADDON, ns = ...

local Items = {}
ns.Items = Items

local GetInfo, GetInstant = C_Item.GetItemInfo, C_Item.GetItemInfoInstant
local LAST_BAG = NUM_BAG_SLOTS or 4

Items.waiting = {} -- [itemID] = true while the client still loads its data
Items.UNKNOWN_ICON = 134400 -- the question mark

-- What an item is, as in "Two-Handed Swords", and its item level if it is something you wear.
function Items.Kind(item)
	if not item.link and not item.itemID then
		return ""
	end
	local _, _, _, level, _, itemType, subType, _, equipLoc = GetInfo(item.link or item.itemID)
	local kind = subType ~= "" and subType or itemType or ""
	local worn = equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" and equipLoc ~= "INVTYPE_NON_EQUIP" and equipLoc ~= "INVTYPE_BAG"
	if worn and level and level > 1 then
		return kind, level
	end
	return kind
end

-- Adds what the sorting, the categories and the panel need.
function Items.Describe(item)
	local classID, subclassID, _
	if item.link or item.itemID then
		_, _, _, item.equipLoc, _, classID, subclassID = GetInstant(item.link or item.itemID)
		item.quality = item.quality or select(3, GetInfo(item.link or item.itemID))
	end
	if item.itemID then
		Items.waiting[item.itemID] = not GetInfo(item.itemID) or nil
	end
	item.classID, item.subclassID = classID or 99, subclassID or 0
	item.kind, item.level = Items.Kind(item)
	item.category = ns.Layout.CategoryOf(classID, item.quality == 0)
	return item
end

local function IsBound(bag, slot)
	local ok, bound = pcall(function() return C_Item.IsBound(ItemLocation:CreateFromBagAndSlot(bag, slot)) end)
	return ok and bound == true
end

-- What you carry and can send. Things bound to you can't go in a letter, so they are left out.
function Items.Bags()
	local list = {}
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or LAST_BAG do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.hyperlink and not info.isBound and not IsBound(bag, slot) then
				list[#list + 1] = Items.Describe({
					source = "bag", key = ("bag:%d:%d"):format(bag, slot), bag = bag, slot = slot, itemID = info.itemID,
					link = info.hyperlink, name = GetInfo(info.hyperlink) or info.itemName or "...", icon = info.iconFileID,
					quality = info.quality, count = info.stackCount or 1, locked = info.isLocked,
				})
			end
		end
	end
	return list
end

-- Empty places that take any item.
function Items.FreeSlots()
	local free = 0
	for bag = 0, LAST_BAG do
		local count, family = C_Container.GetContainerNumFreeSlots(bag)
		if not family or family == 0 then
			free = free + (count or 0)
		end
	end
	return free
end

-- Whether this many of an item fit onto stacks you already carry.
function Items.FitsOnStacks(itemID, count)
	local size = itemID and C_Item.GetItemMaxStackSizeByID(itemID) or 1
	if size <= 1 then
		return false
	end
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or LAST_BAG do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID == itemID then
				count = count - math.max(0, size - info.stackCount)
			end
		end
	end
	return count <= 0
end
