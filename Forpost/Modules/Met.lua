-- People you met lately: who was in your group, traded with you, or whispered with you. They show in the To list, but they
-- don't count as people you know: a letter with money to one of them still asks.
local ADDON, ns = ...

local Met = {}
ns.Met = Met

local MOST, SAME = 20, 3600 -- names kept; meeting again within the hour changes nothing

ns.defaults.met = {} -- { name, class, level, how, time, faction, realm }, the last one first
ns.defaults.metPeople = true

local HOW = { group = "In your group", trade = "Traded with you", whisper = "Whispered with you" }

local function Hidden(value) -- the game can keep a name from addons, for example in a fight
	return issecretvalue and issecretvalue(value) or false
end

function Met:Add(name, how, class, level)
	if not ns.db.metPeople or not name or Hidden(name) or name == "" or name == UNKNOWNOBJECT or name:find("-", 1, true) and not (RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()) then
		return -- a dash means another realm, where mail doesn't go
	elseif name == ns.People:Me() or ns.db.people[name] then
		return
	end
	local list, now, old = ns.db.met, time(), nil
	for i, who in ipairs(list) do
		if strlower(who.name) == strlower(name) then
			if i > 1 or now - who.time >= SAME or who.how ~= how then
				old = table.remove(list, i)
			else
				who.class, who.level = class or who.class, level or who.level
				return
			end
			break
		end
	end
	table.insert(list, 1, { name = name, class = class or old and old.class, level = level or old and old.level, how = how, time = now,
		faction = UnitFactionGroup("player"), realm = GetRealmName() })
	list[MOST + 1] = nil
end

local function Ago(when)
	local days = math.floor((time() - when) / 86400)
	return days < 1 and "today" or days == 1 and "yesterday" or days .. " days ago"
end

-- Those this character can write to: add(name, note, class, level, from, met).
function Met:Each(add)
	for _, who in ipairs(ns.db.metPeople and ns.db.met or {}) do
		if who.faction == UnitFactionGroup("player") and who.realm == GetRealmName() then
			add(who.name, nil, who.class, who.level, nil, HOW[who.how] .. " " .. Ago(who.time))
		end
	end
end

local function AddUnit(unit, how)
	if UnitExists(unit) and UnitIsPlayer(unit) then
		local name = ns.People:NameOf(unit)
		local _, class = UnitClass(unit)
		local level = UnitLevel(unit)
		Met:Add(name, how, not Hidden(class) and class or nil, not Hidden(level) and level and level > 0 and level or nil)
	end
end

local grouped = {} -- names in the group now: only newcomers are added
local function Group()
	local now = {}
	if not IsInRaid() then -- a raid would push everyone else off the list
		for i = 1, 4 do
			local name = UnitExists("party" .. i) and ns.People:NameOf("party" .. i)
			if name and not Hidden(name) then
				now[name] = true
				if not grouped[name] then
					AddUnit("party" .. i, "group")
				end
			end
		end
	end
	grouped = now
end

local function Whisper(name, flags, guid)
	if Hidden(name) or not name or flags and not Hidden(flags) and flags == "GM" then
		return
	end
	local class
	if guid and not Hidden(guid) and guid ~= "" and GetPlayerInfoByGUID then
		class = select(2, GetPlayerInfoByGUID(guid))
	end
	Met:Add(Ambiguate(name, "none"), "whisper", class)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "UNIT_NAME_UPDATE", "TRADE_SHOW", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM" }) do
	events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, ...)
	if not ns.db.metPeople then
		return
	elseif event == "TRADE_SHOW" then
		AddUnit("NPC", "trade") -- the game's name for whoever a window is about
	elseif event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_WHISPER_INFORM" then
		Whisper(select(2, ...), (select(6, ...)), (select(12, ...)))
	else
		Group()
	end
end)
