-- Copies what Posty (Forever) knows into our own lists, when the player asks for it: names, notes, characters of friends,
-- sent mail, and which items it never attaches. It only reads Posty's data in memory. Copying again adds only what is new.
local ADDON, ns = ...

local Copy = {}
ns.PostyCopy = Copy

ns.defaults.postyCopied = false -- when it was last done

local function Word(count, one, many)
	return count .. " " .. (count == 1 and one or many)
end

local function Address(name, realm)
	if RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() or not realm or realm == "" or realm == GetRealmName() then
		return name
	end
	return name .. "-" .. realm:gsub("[%s%-']", "")
end

local function Filled(text)
	return text and text ~= "" and text or nil
end

-- Posty writes names of notes in small letters. This finds how the name is really written.
local function Spelled(name)
	for _, group in ipairs(ns.People:Groups()) do
		for _, who in ipairs(group.items) do
			if strlower(who.name) == name then
				return who.name
			end
		end
	end
	return (name:gsub("%f[%a]%a", string.upper))
end

local PARTS = {
	{ "character", "characters", function(db)
		local count = 0
		for _, entry in ipairs(db.global.BlackBook.alts) do
			local name, realm, faction, level, class = strsplit("|", entry)
			if Filled(name) and not ns.db.people[name] then
				ns.db.people[name] = { class = Filled(class), level = tonumber(level), faction = faction, realm = realm }
				count = count + 1
			end
		end
		return count
	end },
	{ "pinned name", "pinned names", function(db)
		local count = 0
		for _, entry in ipairs((db.global.QuickRecipients or {}).pinned or {}) do
			local name, class = strsplit("|", entry)
			if Filled(name) and not ns.People:Pinned(name) then
				ns.People:TogglePin({ name = name, class = Filled(class) })
				count = count + 1
			end
		end
		return count
	end },
	{ "contact", "contacts", function(db)
		local count = 0
		local function Add(book)
			for _, name in ipairs(type(book) == "table" and book.contacts or {}) do
				count = count + (ns.People:AddContact(name) and 1 or 0)
			end
		end
		Add(db.profile.BlackBook)
		for _, profile in pairs(type(db.sv) == "table" and db.sv.profiles or {}) do
			Add(profile.BlackBook)
		end
		return count
	end },
	{ "recent name", "recent names", function(db)
		local names = {}
		for _, entry in ipairs(db.profile.BlackBook.recent) do
			local name, realm, faction = strsplit("|", entry)
			if Filled(name) and faction == UnitFactionGroup("player") then
				names[#names + 1] = Address(name, realm)
			end
		end
		return ns.People:AddRecent(names)
	end },
	{ "note", "notes", function(db)
		local count = 0
		for name, text in pairs(db.global.Notes or {}) do
			if Filled(text) and not ns.People:Note(name) then
				ns.People:SetNote(Spelled(name), text)
				count = count + 1
			end
		end
		return count
	end },
	{ "character of friends", "characters of friends", function(db)
		local count = 0
		for _, friend in pairs(db.global.BNetFriendAlts or {}) do -- whose they are stays behind
			for key, data in pairs(friend.chars or {}) do
				local name, realm = strsplit("|", key)
				local faction, level, class, project, seen = strsplit("|", data)
				if not Filled(project) or not WOW_PROJECT_ID or tonumber(project) == WOW_PROJECT_ID then
					count = count + (ns.Friends:Add(name, realm, faction, level, Filled(class), tonumber(seen) or 0) and 1 or 0)
				end
			end
		end
		return count
	end },
	{ "sent letter", "sent letters", function(db)
		local list = {}
		for _, entry in ipairs((db.global.History or {}).entries or {}) do
			local items = {}
			for i, item in ipairs(entry.items or {}) do
				local link = item.link or ""
				local id = tonumber(link:match("item:(%d+)"))
				items[i] = { link = link:find("|H", 1, true) and link or nil, name = link:match("%[(.-)%]") or Filled(link) or "...", itemID = id, icon = item.icon, count = item.count or 1,
					quality = id and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id) or nil }
			end
			if entry.t and entry.to then
				list[#list + 1] = { type = "sent", time = entry.t, from = entry.from, who = entry.to, subject = Filled(entry.subject) or "No subject", body = entry.body, money = entry.money or 0, cod = entry.cod or 0, items = items }
			end
		end
		return ns.Sent:Merge(list)
	end },
	{ "item never to attach", "items never to attach", function(db)
		local count = 0
		for id, never in pairs(db.global.QuickAttachExclude or {}) do
			if never and not ns.db.neverItems[id] then
				ns.db.neverItems[id] = { name = C_Item.GetItemInfo(id) or "Item " .. id, icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) }
				count = count + 1
			end
		end
		return count
	end },
	{ "type with a name", "types with a name", function(db)
		local count = 0
		for _, entry in ipairs((db.profile.QuickAttach or {}).QAbuttons or {}) do
			local name, class, sub = strsplit("|", entry)
			class, sub = tonumber(class), tonumber(sub)
			local kind = class == 7 and (sub == -1 and "goods" or sub) or class == 3 and 4 or sub == -1 and ns.Layout.CategoryOf(class, false) or nil
			if Filled(name) and kind and not ns.db.goesTo["type:" .. kind] then
				ns.db.goesTo["type:" .. kind] = name
				count = count + 1
			end
		end
		return count
	end },
}

-- Says what came over. A part that Posty keeps differently one day is named, and the others still work.
function Copy:Run()
	local got, failed = {}, {}
	local db = type(PostyForever) == "table" and PostyForever.db
	if type(db) ~= "table" then
		self.words = "Posty isn't running, so there is nothing to copy."
		return
	end
	for _, part in ipairs(PARTS) do
		local ok, count = pcall(part[3], db)
		if not ok then
			failed[#failed + 1] = part[2]
		elseif count > 0 then
			got[#got + 1] = Word(count, part[1], part[2])
		end
	end
	ns.db.postyCopied = time()
	self.words = (got[1] and "Copied " .. table.concat(got, ", ") .. "." or "Nothing new to copy.") .. (failed[1] and " Couldn't read: " .. table.concat(failed, ", ") .. "." or "")
	ns:Print(self.words:sub(1, 1):lower() .. self.words:sub(2))
end
