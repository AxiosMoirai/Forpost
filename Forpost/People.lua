-- Who you may want to write to: your own characters, people you wrote to before, friends, guild, and what the address books
-- of other addons know.
local ADDON, ns = ...

local People = {}
ns.People = People

local RECENT = 12 -- names kept

ns.defaults.people = {} -- [name] = { class, level, faction, realm }: your own characters, seen when they log in
ns.defaults.pinned = {} -- { name, class, level }, in the order you pinned them
ns.defaults.contacts = {} -- { name }: copied from another addon
ns.defaults.notes = {} -- [name in small letters] = { name, text }: your notes on people
ns.defaults.recent = {} -- names, the last one written to first

-- Names on WoW Forever can have two parts, and mail needs both.
function People:NameOf(unit)
	local name, surname = UnitName(unit)
	if issecretvalue and (issecretvalue(name) or issecretvalue(surname)) then
		return nil
	end
	if surname and surname ~= "" and RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() then
		local consts = Constants and Constants.CharacterNameSeparatorConsts
		return name .. (consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
	elseif surname and surname ~= "" and unit ~= "player" then
		return name .. "-" .. surname -- there it is the name of another realm
	end
	return name
end

local function FullName()
	return People:NameOf("player")
end

function People:Me()
	return FullName()
end

function People:Remember()
	local _, class = UnitClass("player")
	local old = ns.db.people[FullName()]
	ns.db.people[FullName()] = { skills = old and old.skills, class = class, level = UnitLevel("player"), faction = UnitFactionGroup("player"), realm = GetRealmName() }
end

function People:Wrote(name)
	local recent = ns.db.recent
	for i = #recent, 1, -1 do
		if strlower(recent[i]) == strlower(name) then
			table.remove(recent, i)
		end
	end
	table.insert(recent, 1, name)
	recent[RECENT + 1] = nil
end

-- The place of a name among those you pinned, or nil.
function People:Pinned(name)
	name = strlower(strtrim(name))
	for i, who in ipairs(ns.db.pinned) do
		if strlower(who.name) == name then
			return i
		end
	end
end

-- Returns true when the name is new.
function People:AddContact(name)
	name = strtrim(name or "")
	for _, who in ipairs(ns.db.contacts) do
		if strlower(who.name) == strlower(name) then
			return false
		end
	end
	if name ~= "" then
		table.insert(ns.db.contacts, { name = name })
	end
	return name ~= ""
end

-- Puts names behind those you wrote to last, as far as there is room, and returns how many.
function People:AddRecent(names)
	local recent, has, count = ns.db.recent, {}, 0
	for _, name in ipairs(recent) do
		has[strlower(name)] = true
	end
	for _, name in ipairs(names) do
		if not has[strlower(name)] and #recent < RECENT then
			has[strlower(name)] = true
			recent[#recent + 1] = name
			count = count + 1
		end
	end
	return count
end

-- Takes a name off every list of ours that it can come off. Returns true if it was on one. look: only tell.
function People:Forget(name, look)
	local key, found = strlower(strtrim(name)), false
	for _, list in ipairs({ ns.db.recent, ns.db.contacts, ns.db.met }) do
		for i = #list, 1, -1 do
			if strlower(type(list[i]) == "table" and list[i].name or list[i]) == key then
				found = true
				if not look then
					table.remove(list, i)
				end
			end
		end
	end
	for _, list in ipairs({ ns.db.friendChars, ns.db.people }) do
		for own in pairs(list) do
			if strlower(own) == key and own ~= FullName() then
				found = true
				if not look then
					list[own] = nil
				end
				break
			end
		end
	end
	return found
end

function People:Note(name)
	local note = ns.db.notes[strlower(strtrim(name))]
	return note and note.text
end

function People:SetNote(name, text)
	name = strtrim(name)
	ns.db.notes[strlower(name)] = text ~= "" and { name = name, text = text } or nil
end

function People:TogglePin(who)
	local at = self:Pinned(who.name)
	if at then
		table.remove(ns.db.pinned, at)
	else
		table.insert(ns.db.pinned, { name = strtrim(who.name), class = who.class, level = who.level })
	end
end

local function Friends(add)
	for i = 1, C_FriendList.GetNumFriends() or 0 do
		local info = C_FriendList.GetFriendInfoByIndex(i)
		if info and info.name then
			add(info.name, info.connected and "Online" or "Offline", nil, info.level)
		end
	end
end

local function Guild(add)
	if not IsInGuild() then
		return
	end
	local online, offline = {}, {}
	for i = 1, (GetNumGuildMembers()) or 0 do
		local name, _, _, level, _, _, _, _, on, _, class = GetGuildRosterInfo(i)
		if name then
			table.insert(on and online or offline, { name, on and "Online" or "Offline", class, level })
		end
	end
	for _, list in ipairs({ online, offline }) do
		table.sort(list, function(a, b) return a[1] < b[1] end)
		for _, who in ipairs(list) do
			add(unpack(who, 1, 4))
		end
	end
end

-- WoW Forever has names of two parts that are unique, so there the realm says nothing about who can be reached.
function People:AnyRealm()
	return RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() or (self:Me() or ""):find(" ", 1, true) ~= nil
end

-- For /forpost log: numbers only.
function People:Log()
	local kept, faction = 0, 0
	for _, info in pairs(ns.db.people) do
		kept, faction = kept + 1, faction + (info.faction ~= UnitFactionGroup("player") and 1 or 0)
	end
	return ("Your characters: %d known, this one included. On the other faction %d. Listed under To: up to %d."):format(kept, faction, #self:Mine())
end

-- Your own characters this one can write to.
function People:Mine()
	local list = {}
	for name, info in pairs(ns.db.people) do
		if info.faction == UnitFactionGroup("player") and (info.realm == GetRealmName() or self:AnyRealm()) then
			list[#list + 1] = name
		end
	end
	table.sort(list)
	return list
end

-- Groups of { name, note, class, level, key, source = "person", blocked = { short, why } when this character can't write to them }. filter: only names that start with it, or have it in your note. Each name once. all: everyone you know, also what is turned off, without those you only met.
function People:Groups(filter, all)
	local recent = all or ns.Options:Value("recentNames") -- off while another addon keeps this list
	filter = strlower(strtrim(filter or ""))
	local seen = { [strlower(FullName() or "")] = true }
	local groups = {}
	local function Group(name, fill)
		local group = { key = name, name = name, items = {} }
		pcall(fill, function(who, note, class, level, from, met, blocked, owner)
			local short = Ambiguate and Ambiguate(who, "none") or who
			local key = strlower(short)
			if not seen[key] and (key:sub(1, #filter) == filter or #filter > 2 and strlower(self:Note(short) or ""):find(filter, 1, true)) then
				seen[key] = true
				table.insert(group.items, { source = "person", key = "person:" .. key, name = short, note = note, class = class, level = level, from = from, met = met, blocked = blocked, owner = owner })
			end
		end)
		if group.items[1] then
			groups[#groups + 1] = group
		end
	end
	local contacts = ns.MailPartners:Contacts()
	local function Theirs(kinds, add)
		for _, contact in ipairs(contacts) do
			if kinds[contact.kind] then
				add(contact.name, nil, contact.class, contact.level, contact.from)
			end
		end
	end
	Group("Pinned", function(add)
		for _, who in ipairs(ns.db.pinned) do
			local mine = ns.db.people[who.name]
			add(who.name, nil, mine and mine.class or who.class, mine and mine.level or who.level)
		end
		Theirs({ pinned = true }, add)
	end)
	Group("Your characters", function(add)
		for _, name in ipairs(self:Mine()) do
			local info = ns.db.people[name]
			add(name, nil, info.class, info.level)
		end
		Theirs({ alt = true }, add)
	end)
	Group("Recent", function(add)
		for _, name in ipairs(recent and ns.db.recent or {}) do
			add(name)
		end
		Theirs({ recent = true }, add)
	end)
	Group("Contacts", function(add)
		local noted = {}
		for _, note in pairs(ns.db.notes) do
			noted[#noted + 1] = note.name
		end
		table.sort(noted)
		for _, name in ipairs(noted) do
			add(name)
		end
		for _, who in ipairs(ns.db.contacts) do
			add(who.name)
		end
		Theirs({ helper = true, contact = true }, add)
	end)
	local before = #groups + 1
	Group("Friends", Friends)
	Group("Guild", Guild)
	if not all then -- those you only met are no people you know. They stand before the guild, which can be long.
		for _, group in ipairs({ { "Recently met", ns.Met }, { "Friends' characters", ns.Friends }, { "Friends on the other faction", ns.Friends, true } }) do
			local count = #groups
			Group(group[1], function(add) group[2]:Each(add, group[3]) end)
			local friends = group[2] == ns.Friends and not group[3] and filter == "" and ns.Friends:Missing()
			if friends then
				if #groups == count then
					groups[count + 1] = { key = group[1], name = group[1], items = {} }
				end
				groups[count + 1].count = #groups[count + 1].items -- the hint is nobody
				table.insert(groups[count + 1].items, { source = "info", key = "info:friends", name = "Someone missing?", blocked = { short = "", why = "You have " .. friends .. " Battle.net "
					.. (friends == 1 and "friend" or "friends") .. ". The game only says which character they play while they are online, so each shows up here once you were both online." } })
			end
			if #groups > count then
				table.insert(groups, before, table.remove(groups))
				before = before + 1
			end
		end
	end
	return groups
end

-- Whether you know them: anyone on the lists counts.
function People:Knows(name)
	name = strlower(strtrim(name))
	for _, group in ipairs(self:Groups(nil, true)) do
		for _, who in ipairs(group.items) do
			if strlower(who.name) == name then
				return true
			end
		end
	end
	return false
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:SetScript("OnEvent", function() People:Remember() end)
