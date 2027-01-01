-- What other addons bring to the mailbox, for a mail window of ours: their address books, their send buttons, their
-- history, and whether one of them is busy collecting or shows a mail window of its own.
-- We call their running functions and read their settings in memory. None of their code is in here, nothing is
-- written to them, and every call is protected: when a later version changes, that part goes quiet and the rest stays.
-- It draws nothing. The window decides what to show.
local ADDON, ns = ...

local Partners = {}
ns.MailPartners = Partners

local BUSY = 2.5 -- seconds after another addon's last take during which it counts as still collecting

local function Loaded(name)
	return C_AddOns.IsAddOnLoaded(name) and true or false
end

local function Title(name)
	local title = C_AddOns.GetAddOnMetadata(name, "Title") or name
	return strtrim((title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")))
end

-- Runs fn and gives its first result, or nil when it fails.
local function Try(fn, ...)
	local ok, result = pcall(fn, ...)
	if ok then
		return result
	end
end

---------------------------------------------------------------------------------------------------------------
-- Address books
---------------------------------------------------------------------------------------------------------------

local ORDER = { pinned = 0, alt = 1, helper = 2, contact = 3, recent = 4 }

local function FromPosty(add)
	local posty = PostyForever
	local db, faction, realm = posty.db, UnitFactionGroup("player"), GetRealmName()
	local oneRealm = RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()
	local function Address(name, itsRealm)
		return (oneRealm or itsRealm == realm) and name or (name .. "-" .. itsRealm:gsub("[%s%-']", ""))
	end
	local quick = db.global.QuickRecipients -- the names pinned beside its mail window: "name|CLASS"
	for _, entry in ipairs(type(quick) == "table" and type(quick.pinned) == "table" and quick.pinned or {}) do
		local name, class = strsplit("|", entry)
		add(name, "pinned", "Posty_Forever", class ~= "" and class or nil)
	end
	for _, entry in ipairs(db.global.BlackBook.alts) do
		local name, itsRealm, itsFaction, level, class = strsplit("|", entry)
		if itsFaction == faction then
			add(Address(name, itsRealm), "alt", "Posty_Forever", class, tonumber(level))
		end
	end
	for _, name in ipairs(db.profile.BlackBook.contacts) do
		add(name, "contact", "Posty_Forever")
	end
	for _, entry in ipairs(db.profile.BlackBook.recent) do
		local name, itsRealm, itsFaction = strsplit("|", entry)
		if itsFaction == faction then
			add(Address(name, itsRealm), "recent", "Posty_Forever")
		end
	end
end

local function FromProfiteer(add)
	local db = ForeverProfiteer.db
	for _, key in ipairs({ "deMailTo", "ahMailTo", "bwMailTo" }) do
		add(db[key], "helper", "ForeverProfiteer")
	end
end

-- The names this character goes by. UnitName can be the first name alone, and another character can share it, so
-- it is only used when nobody knows the full one.
local function Me()
	local full = PostyForever and Try(function() return PostyForever:PlayerName() end)
		or ForeverProfiteer and Try(function() return ForeverProfiteer:CharName() end)
		or UnitName("player")
	return strlower(full or "")
end

-- Everyone the other addons know, best first: { name, kind = "pinned" | "alt" | "helper" | "contact" | "recent", from = title of
-- the addon, class, level }. Each name once, never yourself. Recent names stay newest first.
function Partners:Contacts()
	local list, seen = {}, { [Me()] = true }
	local function add(name, kind, from, class, level)
		name = type(name) == "string" and strtrim(name) or ""
		local key = strlower(name)
		if name ~= "" and not seen[key] then
			seen[key] = true
			list[#list + 1] = { name = name, kind = kind, from = Title(from), class = class, level = level, at = #list }
		end
	end
	if ns.db.postyNames and Loaded("Posty_Forever") then
		pcall(FromPosty, add)
	end
	if ns.db.profiteerNames and Loaded("ForeverProfiteer") then
		pcall(FromProfiteer, add)
	end
	table.sort(list, function(a, b)
		if a.kind ~= b.kind then
			return ORDER[a.kind] < ORDER[b.kind]
		end
		return a.at < b.at
	end)
	return list
end

---------------------------------------------------------------------------------------------------------------
-- Their buttons, as rows for our window
---------------------------------------------------------------------------------------------------------------

local SEND = {
	{ which = "de", key = "deMailTo", label = "Send to disenchanter", list = function(fp) return (fp.DENext:MailList()) end },
	{ which = "ah", key = "ahMailTo", label = "Send to AH seller", list = function(fp) return (fp.modules.Mailbox.SellerList("ah")) end },
	{ which = "bw", key = "bwMailTo", label = "Send to Blackwater seller", list = function(fp) return (fp.modules.Mailbox.SellerList("bw")) end },
}

local function ProfiteerActions(add)
	local fp = ForeverProfiteer
	local box = fp.modules.Mailbox
	if type(box.Send) ~= "function" or type(box.Sending) ~= "function" then
		return
	end
	local me = Me()
	for _, row in ipairs(SEND) do
		local to = strtrim(tostring(fp.db[row.key] or ""))
		local off = row.which == "de" and fp.db.mailDEButton == false
		if to ~= "" and strlower(to) ~= me and not off then
			local stacks = Try(row.list, fp)
			if type(stacks) == "table" then
				add({
					id = "profiteer-" .. row.which, from = Title("ForeverProfiteer"), label = row.label, to = to,
					count = #stacks, stacks = stacks, asks = true, -- the window asks first, with the name and the count
					-- Several letters, one after another. Pressing it again while it runs stops it.
					run = function() return pcall(box.Send, box, row.which, true) end,
					running = function() return Try(box.Sending) and true or false end,
				})
			end
		end
	end
end

local function PostyActions(add)
	local posty = PostyForever
	local history = posty:GetModule("History", true)
	if type(posty.OpenHistory) == "function" and history and history:IsEnabled() then
		add({
			id = "posty-history", from = Title("Posty_Forever"), label = "Sent mail history",
			run = function() return pcall(posty.OpenHistory, posty) end,
			mouse = true, -- a window of its own, which has no controller support
		})
	end
end

local PICKS = {
	{ which = "de", name = "To disenchant", icon = "Interface\\Icons\\INV_Enchant_Disenchant" },
	{ which = "ah", name = "For the auction house", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
	{ which = "bw", name = "For Blackwater", icon = "Interface\\Icons\\INV_Misc_Coin_04" },
}
local picks, pickedAt

-- What another addon would mail, whoever it goes to: { { key, name, icon, from, places = { ["bag:slot"] = true } } }.
-- It looks at prices for every item, so the answer is kept for a few seconds.
function Partners:Picks()
	if not ns.db.profiteerPicks then
		return {}
	elseif picks and GetTime() - pickedAt < 5 then
		return picks
	end
	picks, pickedAt = {}, GetTime()
	if Loaded("ForeverProfiteer") and ForeverProfiteer then
		for i, pick in ipairs(PICKS) do
			local stacks = Try(SEND[i].list, ForeverProfiteer)
			local places = {}
			for _, stack in ipairs(type(stacks) == "table" and stacks or {}) do
				if type(stack) == "table" and stack.bag and stack.slot then
					places[stack.bag .. ":" .. stack.slot] = true
				end
			end
			if next(places) then
				picks[#picks + 1] = { key = pick.which, name = pick.name, icon = pick.icon, from = Title("ForeverProfiteer"), places = places }
			end
		end
	end
	return picks
end

-- What to offer beside our own buttons: { id, from, label, run, and maybe to, count, stacks, asks, running, mouse }.
function Partners:Actions()
	local list = {}
	local function add(row)
		list[#list + 1] = row
	end
	if ns.db.profiteerSend and Loaded("ForeverProfiteer") then
		pcall(ProfiteerActions, add)
	end
	if Loaded("Posty_Forever") then
		pcall(PostyActions, add)
	end
	return list
end

---------------------------------------------------------------------------------------------------------------
-- One at a time: is another addon taking mail right now?
---------------------------------------------------------------------------------------------------------------

local ours = 0
local lastTake, lastBy

-- Every take of our own goes through here, so it isn't mistaken for another addon's.
function Partners:Take(fn, ...)
	ours = ours + 1
	local ok, problem = pcall(fn, ...)
	ours = ours - 1
	if not ok then
		error(problem, 0)
	end
end

-- The addon closest to the call we were told about, or nil when it was the game itself.
local function Caller()
	for line in (debugstack(3) or ""):gmatch("[^\n]+") do
		local name = line:match("[Aa]dd[Oo]ns[/\\]([^/\\%]]+)[/\\]")
		if name and name ~= ADDON then
			return not name:find("^Blizzard_") and name or nil
		end
	end
end

local opened -- when this visit to the mailbox began
local someoneTook, hadSomething = false, false

local function Saw()
	if ours == 0 then
		lastTake, lastBy = GetTime(), Caller()
		if lastBy and opened and GetTime() - opened < 1 then -- too soon for a button you pressed
			someoneTook = true
			ns.db.seenDoing.autoTake = lastBy
		end
	end
end
hooksecurefunc("TakeInboxMoney", Saw)
hooksecurefunc("TakeInboxItem", Saw)

-- While something else is taking mail: true and the addon's title (no title when it is the game itself).
function Partners:Busy()
	if lastTake and GetTime() - lastTake < BUSY then
		return true, lastBy and Title(lastBy) or nil
	end
	return false
end

---------------------------------------------------------------------------------------------------------------
-- Who does what: which of our own functions another addon covers, so that ours can stay out of its way. Only what works while
-- our window is open counts. What an addon does in the game's own mail window is out of reach then, so ours stays on and the
-- options only mention it.
---------------------------------------------------------------------------------------------------------------

local Others = {}
ns.Others = Others
ns.defaults.seenDoing = {} -- [what] = folder of the addon that was seen doing it

local function PostyHas(module)
	return Loaded("Posty_Forever") and Try(function() return PostyForever:GetModule(module, true):IsEnabled() end) and true or false
end

-- Posty writes down every name you send to, also from our window, and each character that logs in. It covers our lists once
-- it knows every character that we do.
local function PostyHasNames()
	if not ns.db.postyNames or not PostyHas("BlackBook") then
		return false
	end
	local known = { [Me()] = true }
	for _, contact in ipairs(Partners:Contacts()) do
		known[strlower(contact.name)] = true
	end
	for _, name in ipairs(ns.People:Mine()) do
		if not known[strlower(name)] and name ~= ns.People:Me() then
			return false
		end
	end
	return true
end

-- what: "names" or "autoTake". The title of the addon that does it in our place, or nil.
function Others:Handles(what)
	if what == "names" then
		return PostyHasNames() and Title("Posty_Forever") or nil
	end
	if what == "trades" or what == "petitions" then -- one module does both
		return PostyHas("TradeBlock") and Title("Posty_Forever") or nil
	end
	local seen = ns.db.seenDoing[what]
	return seen and Loaded(seen) and Title(seen) or nil
end

local ALSO = {
	names = { "Posty_Forever", function() return ns.db.postyNames and PostyHas("BlackBook") end, "adds names", "adds its names to the lists too, and no name shows twice." },
	forward = { "Posty_Forever", function() return PostyHas("Forward") end, "game window only" },
	returning = { "Posty_Forever", function() return PostyHas("Select") end, "game window only" },
	history = { "Posty_Forever", function() return PostyHas("History") end, "own window", "keeps sent mail only, in a window of its own that needs the mouse." },
}

-- An addon that does something like it without covering it: its title, a few words, and a sentence. Or nil.
function Others:Also(what)
	local entry = ALSO[what]
	if entry and Loaded(entry[1]) and Try(entry[2]) then
		return Title(entry[1]), entry[3], entry[4] or "does this only in the game's own mail window, so ours stays on here."
	end
end

local LOOK_BACK = 6 -- seconds after which a full mailbox means that nobody empties it by itself any more
local visits = CreateFrame("Frame")
visits:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
visits:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
visits:SetScript("OnEvent", function(_, event, kind)
	if kind ~= Enum.PlayerInteractionType.MailInfo then
		return
	elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
		opened = nil
		return
	end
	opened, someoneTook, hadSomething = GetTime(), false, false
	local visit = opened
	C_Timer.After(LOOK_BACK, function()
		if opened == visit and hadSomething and not someoneTook then
			ns.db.seenDoing.autoTake = nil
		end
	end)
end)
ns:On("LETTERS_CHANGED", function()
	if opened and not hadSomething and GetTime() - opened < 3 then
		for _, letter in ipairs(ns.Mail:Letters()) do
			hadSomething = hadSomething or ns.Mail.CanTake(letter)
		end
	end
end)

---------------------------------------------------------------------------------------------------------------
-- Forever Profiteer's floating buttons, which would lie over our window
---------------------------------------------------------------------------------------------------------------

local SPOT = "mailButtonsOff" -- the name it saves the place of its mail buttons under
local nowhere = CreateFrame("Frame", nil, UIParent)
nowhere:Hide()
local holder
local covered = false

-- Its frame stays "shown" in there, so that addon goes on as usual. Its place is left alone, because it saves that.
local function Place()
	local parent = covered and ns.db.profiteerCover and nowhere or UIParent
	if holder and holder:GetParent() ~= parent then
		local strata, level = holder:GetFrameStrata(), holder:GetFrameLevel()
		holder:SetParent(parent)
		holder:SetFrameStrata(strata)
		holder:SetFrameLevel(level)
	end
end

-- After the option changed.
function Partners:Recover()
	Place()
end

-- Call with true as our window opens and with false as it closes.
function Partners:Cover(on)
	covered = on and true or false
	Place()
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function()
	local widgets = Loaded("ForeverProfiteer") and ForeverProfiteer and ForeverProfiteer.Widgets
	if type(widgets) == "table" and type(widgets.PlaceBeside) == "function" then
		hooksecurefunc(widgets, "PlaceBeside", function(frame, _, spot)
			if spot == SPOT then
				holder = frame
				Place()
			end
		end)
	end
end)

---------------------------------------------------------------------------------------------------------------
-- Another mail window
---------------------------------------------------------------------------------------------------------------

-- By the name in the game's addon list, because we have not seen their folders. Only used to put a name to it.
local WINDOWS = { "ForeverMail", "Kerzo Postal Suite", "Parcel", "ForviMail", "MailPad", "PadMail" }

local function Plain(text)
	return strlower((text:gsub("[^%a]", "")))
end

-- Ask about half a second after the mailbox opens, before our window covers or fades anything. True when the game's
-- own mail window is out of sight although the mailbox is open, which means that another addon shows one instead.
-- Then the title of that addon, when we know it.
function Partners:OtherWindow()
	if not C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.MailInfo) then
		return false
	end
	local frame = MailFrame
	local right, left = frame:GetRight(), frame:GetLeft()
	local seen = frame:IsVisible() and frame:GetEffectiveAlpha() > 0.05
		and right and right > 0 and left < UIParent:GetRight() * UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
	if seen then
		return false
	end
	for i = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(i)
		if name ~= ADDON and Loaded(name) then
			local title = Title(name)
			for _, known in ipairs(WINDOWS) do
				if Plain(title):find(Plain(known), 1, true) then
					return true, title
				end
			end
		end
	end
	return true
end

-- The title of a running addon that is known to bring its own mail window, or nil. Works before the mailbox opens.
function Partners:KnownWindow()
	for i = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(i)
		if name ~= ADDON and Loaded(name) then
			local title = Title(name)
			for _, known in ipairs(WINDOWS) do
				if Plain(title):find(Plain(known), 1, true) then
					return title
				end
			end
		end
	end
end
