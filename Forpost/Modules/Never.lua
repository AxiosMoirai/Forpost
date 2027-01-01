-- Items you marked as never to be attached by themselves: a type, a set or a request leaves them in your bags. You can still
-- attach one by hand.
local ADDON, ns = ...

local Never = {}
ns.Never = Never

ns.defaults.neverItems = {} -- [itemID] = { name, icon, quality }
ns.defaults.neverOn = true

function Never:Is(itemID)
	return ns.db.neverOn and itemID and ns.db.neverItems[itemID] ~= nil or false
end

function Never:Toggle(item)
	if ns.db.neverItems[item.itemID] then
		ns.db.neverItems[item.itemID] = nil
	else
		ns.db.neverItems[item.itemID] = { name = item.name, icon = item.icon, quality = item.quality }
	end
end

function Never:Count()
	local count = 0
	for _ in pairs(ns.db.neverItems) do
		count = count + 1
	end
	return count
end

-- The same list without them.
function Never:Free(items)
	local list = {}
	for _, item in ipairs(items) do
		if not self:Is(item.itemID) then
			list[#list + 1] = item
		end
	end
	return list
end
