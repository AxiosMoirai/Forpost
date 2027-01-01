-- The characters your Battle.net friends play, written down as they are seen: the game only tells which one a friend is on
-- now. Only the characters are kept, never whose they are.
local ADDON, ns = ...

local Friends = {}
ns.Friends = Friends

local MOST = 200

ns.defaults.friendChars = {} -- [name in small letters] = { name, class, level, faction, realm, seen }
ns.defaults.friendNames = true
ns.defaults.friendOwners = false

local function Plain(value) -- a value the game doesn't hide from addons, or nil
	if value == nil or issecretvalue and issecretvalue(value) then
		return nil
	end
	return value
end

-- The class as the game's code calls it. Battle.net gives its name in the player's language.
local function ClassToken(class)
	class = Plain(class)
	if not class or class == "" then
		return nil
	end
	for _, names in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
		for token, name in pairs(names) do
			if name == class or token == class then
				return token
			end
		end
	end
end

function Friends:Add(name, realm, faction, level, class, seen)
	if not name or name == "" then
		return false
	end
	local list, key = ns.db.friendChars, strlower(name)
	local old = list[key]
	level = tonumber(level)
	list[key] = { name = name, realm = realm ~= "" and realm or old and old.realm, faction = faction ~= "" and faction or old and old.faction,
		level = level and level > 0 and level or old and old.level, class = class or old and old.class, seen = math.max(seen or time(), old and old.seen or 0) }
	if not old then
		local count, oldest = 0, nil
		for each, who in pairs(list) do
			count = count + 1
			if each ~= key and (not oldest or who.seen < list[oldest].seen) then
				oldest = each
			end
		end
		if count > MOST then
			list[oldest] = nil
		end
	end
	return not old
end

-- What the last look at the friends list found. Numbers only: /forpost log shows them, and people share pictures of that.
local found = { friends = 0, online = 0 }
-- [name in small letters]: characters played right now. With the option on, the value is the friend as the game lets addons show
-- them: a stand-in that only turns into a name on the screen. It stays here in memory: never save, print or log it.
local online = {}

local function Count(what)
	found[what] = (found[what] or 0) + 1
end

local function Look(info, owner)
	if type(info) ~= "table" or not Plain(info.isOnline) and not Plain(info.characterName) and info.characterName == nil then
		return false -- not playing anything
	end
	local program, project = Plain(info.clientProgram), Plain(info.wowProjectID)
	if program and program ~= (BNET_CLIENT_WOW or "WoW") then
		Count("otherGame")
	elseif project and WOW_PROJECT_ID and project ~= WOW_PROJECT_ID then
		Count("otherVersion")
	elseif info.characterName ~= nil and not Plain(info.characterName) then
		Count("hidden")
	elseif not info.characterName or info.characterName == "" then
		Count("noName")
	else
		local name = info.characterName
		Friends:Add(name, Plain(info.realmName) or Plain(info.realmDisplayName), Plain(info.factionName), Plain(info.characterLevel), ClassToken(info.className))
		online[strlower(name)] = owner or true
		Count("here")
		if not name:find(" ", 1, true) then
			Count("oneName") -- mail on WoW Forever needs both names
		end
	end
	return true
end

function Friends:Scan()
	if not ns.db.friendNames or not BNGetNumFriends or not C_BattleNet or not C_BattleNet.GetFriendAccountInfo then
		return
	end
	online, found = {}, { friends = Plain((BNGetNumFriends())) or 0, online = 0 }
	for i = 1, found.friends do
		local account = C_BattleNet.GetFriendAccountInfo(i)
		local owner = ns.db.friendOwners and account and Plain(account.accountName) or nil
		local any, games = false, C_BattleNet.GetFriendNumGameAccounts and C_BattleNet.GetFriendNumGameAccounts(i) or 0
		for j = 1, games do
			any = Look(C_BattleNet.GetFriendGameAccountInfo(i, j), owner) or any
		end
		if games == 0 then
			any = Look(account and account.gameAccountInfo, owner)
		end
		if any then
			Count("online")
		end
	end
end

local function Try()
	local before = online
	local ok = pcall(Friends.Scan, Friends)
	found.failed = not ok
	local changed = false
	for key in pairs(before) do
		changed = changed or not online[key]
	end
	for key in pairs(online) do
		changed = changed or not before[key]
	end
	if changed and ns.window:IsShown() then
		ns.window:Dirty()
	end
end

-- Why this character can't write to them, or nil.
local function Blocked(who)
	local mine = UnitFactionGroup("player")
	if who.faction and mine and who.faction ~= mine and (who.faction == "Horde" or who.faction == "Alliance") then
		return "faction"
	elseif who.realm and who.realm ~= GetRealmName() and not ns.People:AnyRealm() then
		return "realm"
	end
end

-- Everyone seen: those playing now, those who are offline, and last those on another realm. others: those on the other faction.
function Friends:Each(add, others)
	local list = {}
	for key, who in pairs(ns.db.friendNames and ns.db.friendChars or {}) do
		local blocked = Blocked(who)
		if (blocked == "faction") == (others or false) then
			list[#list + 1] = { who = who, blocked = blocked, on = online[key], rank = blocked and 3 or online[key] and 1 or 2 }
		end
	end
	table.sort(list, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		elseif a.who.seen ~= b.who.seen then
			return a.who.seen > b.who.seen
		end
		return a.who.name < b.who.name
	end)
	for _, entry in ipairs(list) do
		local who = entry.who
		add(who.name, entry.on and "Online" or "Offline", who.class, who.level, nil,
			entry.blocked == "faction" and "Plays " .. who.faction or entry.blocked and "On another realm" or "Friend, " .. (entry.on and "online" or "offline"), entry.blocked and
			{ short = entry.blocked == "faction" and "" or "Realm", why = entry.blocked == "faction" and "Plays " .. who.faction .. ". Players report that mail doesn't reach the other faction in WoW Forever."
				or "Plays on another realm, which mail from here doesn't reach." } or nil,
			ns.db.friendOwners and type(entry.on) == "string" and entry.on or nil)
	end
	return #list
end

-- How many Battle.net friends there are, when some of them may still be missing from the list, or nil.
function Friends:Missing()
	local count = 0
	for _ in pairs(ns.db.friendChars) do
		count = count + 1
	end
	return ns.db.friendNames and found.friends > count and found.friends or nil
end

function Friends:Log()
	if not ns.db.friendNames then
		return "Friends' characters: turned off."
	end
	Try()
	local kept, faction, realm = 0, 0, 0
	for _, who in pairs(ns.db.friendChars) do
		local blocked = Blocked(who)
		kept, faction, realm = kept + 1, faction + (blocked == "faction" and 1 or 0), realm + (blocked == "realm" and 1 or 0)
	end
	local function N(what) return found[what] or 0 end
	return ("Battle.net friends: %d, online %d. Characters in this game now: %d, with one name only %d. Left out: other game %d, other WoW %d, no character %d, hidden by the game %d. Kept: %d, other faction %d, other realm %d.%s"):format(
		found.friends, found.online, N("here"), N("oneName"), N("otherGame"), N("otherVersion"), N("noName"), N("hidden"), kept, faction, realm, found.failed and " The look at the list failed." or "")
end

local waiting
local events = CreateFrame("Frame")
for _, event in ipairs({ "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_LIST_SIZE_CHANGED", "BN_CONNECTED", "PLAYER_ENTERING_WORLD", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" }) do
	pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, kind)
	if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
		if kind == Enum.PlayerInteractionType.MailInfo then
			Try()
		end
	elseif not waiting then -- these come in bursts
		waiting = true
		C_Timer.After(3, function()
			waiting = nil
			Try()
		end)
	end
end)
