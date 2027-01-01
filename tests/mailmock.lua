-- The mailbox of the stand-in client. Answers come a moment later, as from a server.
return function(M)
	M.clock = 1798646000
	time = function() return M.clock + math.floor(M.time) end
	date = os.date
	strlower, strsplit = string.lower, function(sep, text) local o = {}; for p in (text .. sep):gmatch("(.-)%" .. sep) do o[#o + 1] = p end return unpack(o) end
	debugstack = function() return "" end
	STANDARD_TEXT_FONT, UNKNOWN, MAIL_REPLY_PREFIX = "font", "Unknown", "RE:"
	AUCTION_SOLD_MAIL_SUBJECT, AUCTION_WON_MAIL_SUBJECT = "Auction successful: %s", "Auction won: %s"
	AUCTION_EXPIRED_MAIL_SUBJECT, AUCTION_REMOVED_MAIL_SUBJECT, AUCTION_OUTBID_MAIL_SUBJECT = "Auction expired: %s", "Auction cancelled: %s", "Outbid on %s"
	AUCTION_INVOICE_MAIL_SUBJECT = "Sale Pending: %s"
	ATTACHMENTS_MAX_SEND, ATTACHMENTS_MAX_RECEIVE = 12, 16
	function UnitLevel() return 23 end
	function UnitFactionGroup() return "Horde" end
	function UnitName(u) return M.player or "Zarena" end
	function Ambiguate(n) return n end
	C_AddOns.GetNumAddOns = function() return #(M.addons or {}) end
	C_AddOns.GetAddOnInfo = function(i) return M.addons[i], M.addons[i] end
	C_AddOns.GetAddOnMetadata = function(n) return M.titles and M.titles[n] or n end
	C_Item.IsBound = function() return false end
	ItemLocation = { CreateFromBagAndSlot = function() return {} end }
	M.friends = { { name = "Grumbar Ironpelt", connected = true, level = 31 }, { name = "Sela Dawnwhisper", connected = false, level = 0 } }
	C_FriendList = { GetNumFriends = function() return #M.friends end, GetFriendInfoByIndex = function(i) return M.friends[i] end }
	M.guild = {}
	function IsInGuild() return #M.guild > 0 end
	function GetNumGuildMembers() return #M.guild end
	function GetGuildRosterInfo(i) local g = M.guild[i]; return g[1], "", 1, g[2], "", "", "", "", g[4], 0, g[3] end

	-- The inbox. A letter: { from, subject, money, cod, days, items = { [slot] = { id, n } }, read, returned, reply, gm, body, bill }
	M.inbox, M.mail, M.later = {}, false, {}
	local function link(id) return ("|cffffffff|Hitem:%d|h[%s]|h|r"):format(id, M.items[id].name) end
	local function soon(fn) M.later[#M.later + 1] = { M.time + (M.lag or .05), fn } end
	local ticker = CreateFrame("Frame"); ticker:SetScript("OnUpdate", function()
		local due = M.later; M.later = {}
		for _, e in ipairs(due) do if e[1] <= M.time then e[2]() else table.insert(M.later, e) end end
	end)
	function GetInboxNumItems() return math.min(#M.inbox, 50), #M.inbox + (M.hidden or 0) end
	function GetInboxHeaderInfo(i) local l = M.inbox[i]; if not l then return end
		return nil, l.icon or "Interface\\Icons\\INV_Letter_15", l.from, l.subject, l.money or 0, l.cod or 0, l.days or 30, 99, l.read, l.returned, false, l.reply, l.gm end
	function HasInboxItem(i, s) return M.inbox[i] and M.inbox[i].items and M.inbox[i].items[s] ~= nil or false end
	function GetInboxItem(i, s) local x = M.inbox[i].items[s]; if x then local t = M.items[x[1]]; return t.name, t.id, t.id, x[2], t.quality, true end end
	function GetInboxItemLink(i, s) local x = M.inbox[i].items[s]; return x and link(x[1]) end
	function GetInboxInvoiceInfo(i) local b = M.inbox[i] and M.inbox[i].bill; if b then return unpack(b, 1, 11) end end
	function GetInboxText(i) local l = M.inbox[i]; M.asked = (M.asked or 0) + 1; if not l.read or not l.body then l.read = true; M.Fire("MAIL_INBOX_UPDATE") end return l.body, nil end
	function InboxItemCanDelete(i) local l = M.inbox[i]; if not l then return end return not l.reply or (l.money or 0) == 0 and next(l.items or {}) == nil end
	local pending = false
	local function gone(l) return (l.money or 0) == 0 and next(l.items or {}) == nil and not l.body and not l.read end
	local function drop(l) for i, x in ipairs(M.inbox) do if x == l then table.remove(M.inbox, i) end end end
	local function answer(fn) assert(M.mail, "no mailbox"); assert(not pending, "two mail commands at once"); pending = true; soon(function() pending = false; fn(); M.Fire("MAIL_INBOX_UPDATE") end) end
	local function put(id, n)
		local most = M.items[id].stack
		for b = 0, 5 do for s = 1, M.bags[b] and M.bags[b].size or 0 do local c = M.bags[b][s]; if c and c.id == id and n > 0 then local m = math.min(n, most - c.n); c.n = c.n + m; n = n - m end end end
		for b = 0, 5 do for s = 1, M.bags[b] and M.bags[b].size or 0 do if n > 0 and not M.bags[b][s] then M.bags[b][s] = { id = id, n = n }; n = 0 end end end
		return n == 0
	end
	function TakeInboxMoney(i) local l = M.inbox[i]; table.insert(M.calls, "money:" .. l.money); answer(function() M.money = M.money + l.money; l.money = 0; if gone(l) then drop(l) end; M.Fire("PLAYER_MONEY") end) end
	function TakeInboxItem(i, s) local l = M.inbox[i]; local x = assert(l.items[s]); table.insert(M.calls, "item:" .. x[1])
		if M.refuse then table.insert(M.calls, "refused"); return end
		answer(function() if put(x[1], x[2]) then l.items[s] = nil; if l.cod then M.money = M.money - l.cod; l.cod = nil end; if gone(l) then drop(l) end; M.Fire("BAG_UPDATE_DELAYED") else M.Fire("MAIL_FAILED") end end) end
	function ReturnInboxItem(i) local l = M.inbox[i]; table.insert(M.calls, "return:" .. l.subject); answer(function() drop(l) end) end
	function DeleteInboxItem(i) local l = M.inbox[i]; M.lost = M.lost or (l.money or 0) > 0 or next(l.items or {}) ~= nil; table.insert(M.calls, "delete:" .. l.subject); answer(function() drop(l) end) end

	-- The letter being written
	M.letter, M.out, M.sendShowing = {}, {}, false
	C_Mail = { IsCommandPending = function() return M.stuck or pending end, IsCODEnabled = function() return not M.noCOD end }
	function SetSendMailShowing(on) M.sendShowing = on end
	function C_Container.PickupContainerItem(b, s) if M.bags[b][s] and not M.bags[b][s].locked then M.held = { "item", b, s } end end
	function C_Container.SplitContainerItem(b, s, n) local x = M.bags[b][s]; assert(n < x.n); if not x.locked then M.held = { "item", b, s, n } end end
	function HasSendMailItem(s) return M.letter[s] ~= nil end
	function GetSendMailItem(s) local h = M.letter[s]; if h then local x = M.bags[h[2]][h[3]]; local t = M.items[x.id]; return t.name, t.id, t.id, h[4] or x.n, t.quality end end
	function GetSendMailItemLink(s) local h = M.letter[s]; return h and link(M.bags[h[2]][h[3]].id) end
	function ClickSendMailItemButton(s, clear)
		local had = M.letter[s]
		if clear then assert(had); M.bags[had[2]][had[3]].locked = nil; M.letter[s] = nil
		elseif M.held and not M.items[M.bags[M.held[2]][M.held[3]].id].nomail then M.letter[s] = M.held; M.bags[M.held[2]][M.held[3]].locked = true; M.held = nil end
		M.Fire("MAIL_SEND_INFO_UPDATE")
	end
	local cod, money = 0, 0
	function SetSendMailCOD(c) cod = c end
	function SetSendMailMoney(c) assert(cod == 0 or c == 0); money = c end
	local function count() local n = 0; for _ in pairs(M.letter) do n = n + 1 end return n end
	function GetSendMailPrice() return 30 * math.max(1, count()) end
	function SendMail(to, subject, body)
		assert(M.mail and M.sendShowing, "SendMail away from the send page"); assert(to ~= "" and subject ~= "")
		if M.cancelQuestion then return end -- the game asked, the player said no: nothing is ever heard of it
		local mail = { to = to, subject = subject, body = body, money = money, cod = cod, items = {} }
		for s = 1, 12 do if M.letter[s] then local h = M.letter[s]; local x = M.bags[h[2]][h[3]]; mail.items[#mail.items + 1] = x.id .. "x" .. (h[4] or x.n) end end
		soon(function()
			if M.failSend then M.Fire("MAIL_FAILED"); return end
			M.money = M.money - money - GetSendMailPrice()
			for _, h in pairs(M.letter) do local x = M.bags[h[2]][h[3]]; if h[4] then x.n, x.locked = x.n - h[4], nil else M.bags[h[2]][h[3]] = nil end end
			M.letter = {}; M.out[#M.out + 1] = mail; cod, money = 0, 0
			M.Fire("MAIL_SEND_SUCCESS"); M.Fire("MAIL_SEND_INFO_UPDATE"); M.Fire("BAG_UPDATE_DELAYED")
		end)
	end
	function CloseMail() if M.mail then M.mail = false; M.closed = (M.closed or 0) + 1
		for _, h in pairs(M.letter) do local x = M.bags[h[2]][h[3]]; if x then x.locked = nil end end; M.letter = {}
		M.Fire("MAIL_CLOSED"); M.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 17); MailFrame:Hide() end end
	C_PlayerInteractionManager.IsInteractingWithNpcOfType = function() return M.mail end
	function M.Talk() M.mail = true; M.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 17); M.interaction.showFunc(); M.Tick(.02); M.Fire("MAIL_INBOX_UPDATE"); M.Tick(.02) end
	function M.Wait(s) for _ = 1, math.ceil(s / .05) do M.Tick(.05) end end

	local mats = { { 40, "Silk Cloth", 7, 1, 20 }, { 41, "Wool Cloth", 7, 1, 20 }, { 42, "Copper Ore", 7, 1, 20 }, { 43, "Tin Ore", 7, 1, 20 }, { 44, "Peacebloom", 7, 1, 20 }, { 45, "Briarthorn", 7, 1, 20 },
		{ 46, "Lesser Magic Essence", 7, 2, 10 }, { 47, "Strange Dust", 7, 1, 20 }, { 48, "Moss Agate", 7, 2, 20 }, { 49, "Shadowgem", 7, 2, 20 }, { 50, "Light Leather", 7, 1, 20 }, { 51, "Medium Leather", 7, 1, 20 } }
	for _, m in ipairs(mats) do M.Item(m[1], m[2], m[3], m[4], 50, m[5]); M.items[m[1]].sub = "Trade Goods" end
	for id, sub in pairs({ [40] = 5, [41] = 5, [42] = 7, [43] = 7, [44] = 9, [45] = 9, [46] = 12, [47] = 12, [48] = 4, [49] = 4, [50] = 6, [51] = 6 }) do M.items[id].subclass = sub end
	M.Item(60, "Staff of Westfall", 2, 3, 4000); M.items[60].sub, M.items[60].loc, M.items[60].level = "Staves", "INVTYPE_2HWEAPON", 25
	M.items[60].text = { "Binds when equipped", { "Two-Hand", "Staff" }, { "50 - 76 Damage", "Speed 3.40" }, "(18.5 damage per second)", "+11 Intellect", "+3 Spirit", "Durability 100 / 100", "Requires Level 20" }
	function M.Letters()
		M.inbox = {
			{ from = "Horde Auction House", subject = "Auction successful: Silk Cloth", money = 9120, days = 29.8, bill = { "seller", "Silk Cloth", "Brokk", 9500, 9900, 95, 475, 0, 0, 0, 20 } },
			{ from = "Horde Auction House", subject = "Auction successful: Shadowgem", money = 21900, days = 29.7, bill = { "seller", "Shadowgem", "Tiriel Moonsong", 23000, 23000, 50, 1150, 0, 0, 0, 4 } },
			{ from = "Horde Auction House", subject = "Auction successful: Moss Agate", money = 8650, days = 28.2, read = true, bill = { "seller", "Moss Agate", "Hulda", 9000, 9000, 100, 450, 0, 0, 0, 2 } },
			{ from = "Horde Auction House", subject = "Auction won: Staff of Westfall", items = { { 60, 1 } }, days = 29.5, bill = { "buyer", "Staff of Westfall", "Dorn Ashmane", 38500, 42000, 0, 0, 0, 0, 0, 1 } },
			{ from = "Horde Auction House", subject = "Auction won: Lesser Magic Essence", items = { { 46, 10 } }, days = 29.1, bill = { "buyer", "Lesser Magic Essence", "Mirelle", 7200, 7200, 0, 0, 0, 0, 0, 10 } },
			{ from = "Horde Auction House", subject = "Auction expired: Gleaming Claymore", items = { { 13, 1 } }, days = 27.4 },
			{ from = "Horde Auction House", subject = "Auction expired: Copper Ore", items = { { 42, 20 } }, days = 2.3 },
			{ from = "Horde Auction House", subject = "Outbid on Cloak of Dusk", money = 41000, days = 29.9 },
			{ from = "Grumbar Ironpelt", subject = "Enchanting mats", items = { { 47, 12 }, { 46, 3 }, { 47, 20 }, { 48, 2 } }, cod = 15000, days = 2.9, reply = true, body = "As agreed. Thanks!" },
			{ from = "Sela Dawnwhisper", subject = "For your tailoring", items = { { 40, 20 }, { 40, 20 }, { 41, 20 }, { 41, 14 }, { 7, 6 }, { 10, 3 } }, money = 5000, days = 30, reply = true,
				body = "Hey! I cleared out my bank and found a pile of cloth I will never use.\n\nThe gold is for the bag you made me last week. If you ever get the pattern for the bigger one, please save me two of them.\n\nSee you in the Barrens!" },
			{ from = "Grumbar Ironpelt", subject = "Raid on Saturday?", days = 0.4, reply = true, read = true, body = "Are you coming on Saturday?" },
			{ from = "The Postmaster", subject = "Recovered Item", items = { { 15, 1 } }, days = 28 },
		}
		for i, l in ipairs({ "Peacebloom", "Briarthorn", "Tin Ore", "Light Leather", "Medium Leather" }) do
			table.insert(M.inbox, 4, { from = "Horde Auction House", subject = "Auction successful: " .. l, money = 1500 * i + 37, days = 29 - i, bill = { "seller", l, "Brokk", 1600 * i, 1600 * i, 20, 80 * i, 0, 0, 0, 20 } })
		end
	end
	M.Letters()
	M.SetBag(0, 16); M.SetBag(1, 16); M.SetBag(2, 14)
	local b, s = 0, 1
	for _, x in ipairs({ { 24, 5 }, { 25, 3 }, { 15, 1 }, { 7, 18 }, { 13, 1 }, { 4, 7 }, { 40, 20 }, { 40, 20 }, { 40, 11 }, { 41, 20 }, { 41, 9 }, { 42, 20 }, { 42, 20 }, { 43, 8 }, { 44, 20 }, { 45, 17 }, { 47, 20 }, { 47, 6 }, { 48, 3 }, { 49, 2 }, { 50, 20 }, { 51, 20 }, { 51, 4 }, { 18, 1 }, { 5, 3 }, { 21, 1 } }) do
		M.bags[b][s] = { id = x[1], n = x[2] }; s = s + 1; if s > M.bags[b].size then b, s = b + 1, 1 end
	end
	-- Posty Forever as far as we use it. alts: names.
	function M.Posty(alts, off) local list = {}; for i, n in ipairs(alts) do list[i] = n .. "|Forever|Horde|20|MAGE" end
		PostyForever = { db = { global = { BlackBook = { alts = list }, QuickRecipients = { pinned = {} } }, profile = { BlackBook = { contacts = {}, recent = { "Posty Pal|Forever|Horde" } } } }, PlayerName = function() return UnitName("player") end,
			GetModule = function(_, name) return { IsEnabled = function() return not (off and off[name]) end } end }
		M.loaded = M.loaded or {}; M.loaded.Posty_Forever = true end
	M.people = { ["Torvald"] = { class = "PALADIN", level = 40, faction = "Horde", realm = "Forever" }, ["Mossbeard"] = { class = "WARRIOR", level = 28, faction = "Horde", realm = "Forever" },
		["Quillen"] = { class = "HUNTER", level = 12, faction = "Horde", realm = "Forever" }, ["Ashka Bankvault"] = { class = "ROGUE", level = 1, faction = "Horde", realm = "Forever" } }
	M.guild = { { "Krogar", 34, "WARRIOR", true }, { "Tiriel Moonsong", 29, "DRUID", true }, { "Yasmin", 40, "MAGE", true }, { "Old Bram", 22, "PRIEST", false }, { "Fenwick", 18, "WARLOCK", false }, { "Hulda", 36, "SHAMAN", false }, { "Orrin", 25, "HUNTER", false } }
end
