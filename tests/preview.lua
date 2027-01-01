-- Draws the real layout as HTML: lua5.1 tests/preview.lua <mode> > out.html. Modes are listed below.
-- tools/preview.py draws the theme too. Item pictures are stand-ins, because the game's icons are not available here.
package.path = "tests/?.lua;" .. package.path
local M = require("mock"); M.World(); require("mailmock")(M); local mode = arg[1]
local ns = M.Load("Forpost")
for name, info in pairs(M.people) do ns.db.people[name] = info end
ns.db.recent = { "Yasmin", "Brokk", "Mirelle" }
local icons = require("gameicons"); C_Texture.GetAtlasInfo = function(a) return icons[a] and {} or nil end
ns.db.buttons = "playstation"; ns.Theme:Apply()
M.Talk()
local function Keys(...) for _, k in ipairs({ ... }) do M.Press(k) end end
local function Find(name) for _ = 1, 60 do local i = ns.window:Focused(); if i and i.name == name then return end; M.Press("RIGHT") end error("no " .. name) end
local MODES = {
	inbox = function() Keys("RIGHT", "DOWN", "DOWN") end,
	all = function() end,
	ticked = function() Keys("RIGHT", "Y", "DOWN", "Y", "DOWN", "Y", "DOWN", "DOWN", "DOWN") end,
	grid = function() ns.db.view = "grid"; ns.window:Refresh(); Keys("RIGHT", "DOWN", "DOWN") end,
	letter = function() ns.window:SetCategory("people", true); Keys("DOWN", "A", "RIGHT") end,
	bill = function() ns.window:SetCategory("sold", true); Keys("A") end,
	pay = function() ns.window:SetCategory("cod", true); Keys("X") end,
	to = function() ns.window:SetTab("send"); Keys("DOWN") end,
	items = function() ns.window:SetTab("send"); Keys("A"); Find("Silk Cloth"); Keys("Y"); Find("Wool Cloth"); Keys("A") end,
	many = function() ns.window:SetTab("send"); Keys("A"); for _ = 1, 15 do Keys("A", "RIGHT") end end,
	money = function() ns.window:SetTab("send"); Keys("A"); ns.window:SetCategory("money", true); Keys("UP", "UP", "RIGHT", "UP", "UP", "UP", "UP", "UP") end,
	text = function() ns.window:SetTab("send"); Keys("A", "RIGHT", "A"); ns.Draft.body = "For the new bags. See you tonight!"; ns.window:SetCategory("text", true) end,
	typing = function() ns.window:SetTab("send"); Keys("RIGHT", "UP", "A"); ns.Draft.to = ""; for _, k in ipairs({ "DOWN", "DOWN", "RIGHT", "RIGHT", "RIGHT", "RIGHT", "RIGHT", "RIGHT", "A", "UP", "UP", "RIGHT", "RIGHT" }) do M.Press(k) end end,
	writing = function() ns.window:SetTab("send"); Keys("A", "RIGHT", "A"); ns.window:SetCategory("text", true); ns.Draft.body = "For the new bags. See you toni"; Keys("DOWN", "A") end,
	pay2 = function() ns.window:SetTab("send"); Keys("A"); Find("Moss Agate"); Keys("A"); ns.window:SetCategory("money", true); Keys("A", "UP", "UP") end,
	nopay = function() M.noCOD = true; ns.window:SetTab("send"); Keys("A"); Find("Moss Agate"); Keys("A"); ns.window:SetCategory("money", true); Keys("A") end,
	types = function() ForeverProfiteer = { db = {}, modules = { Mailbox = { SellerList = function(w) return w == "ah" and { { bag = 0, slot = 9 }, { bag = 0, slot = 10 }, { bag = 1, slot = 3 } } or {} end } }, DENext = { MailList = function() return { { bag = 0, slot = 3 }, { bag = 0, slot = 5 } } end } }
		M.loaded = { ForeverProfiteer = true }; M.titles = { ForeverProfiteer = "Forever Profiteer" }; ns.window:SetTab("send"); Keys("A"); ns.window:SetCategory("types", true); Find("Cloth"); Keys("A") end,
	others = function() M.loaded = { Posty_Forever = true, ForeverProfiteer = true, ControllerForever = true }; ns.Options:Open("others"); Keys("DOWN") end,
	pins = function() ns.db.pinned = { { name = "Ashka Bankvault" }, { name = "Yasmin", class = "MAGE", level = 40 } }; ns.window:SetTab("send"); Keys("RIGHT") end,
	history = function() Keys("X"); M.Wait(20); ns.window:SetTab("history"); Keys("RIGHT", "DOWN") end,
	back = function() ns.window:SetCategory("cod", true); Keys("Y"); ns.window:SetCategory("people", true); Keys("Y"); ns.window:ActivateSide(9) end,
	leaving = function() table.insert(M.inbox, { from = "Mossbeard", subject = "Thanks!", read = true, reply = true, days = 20 }); M.Fire("MAIL_INBOX_UPDATE"); M.Wait(.5); Keys("LEFT"); for _ = 1, 8 do Keys("DOWN") end end,
	clear = function() table.insert(M.inbox, { from = "Mossbeard", subject = "Thanks!", read = true, reply = true, days = 20 }); table.insert(M.inbox, { from = "Sela Dawnwhisper", subject = "Cloth", read = true, reply = true, days = 12 }); M.Fire("MAIL_INBOX_UPDATE"); M.Wait(.5); ns.window:ActivateSide(10); M.Wait(6) end,
	sets = function() ns.db.sets = { { name = "For the bank", types = {}, items = { [47] = "Large Glimmering Shard", [42] = "Copper Ore" } }, { name = "For my tailor", types = {}, items = { [40] = "Silk Cloth", [41] = "Mageweave Cloth", [49] = "Thread" } } }
		for _, set in ipairs(ns.db.sets) do for id in pairs(set.items) do set.items[id] = M.items[id].name end end; ns.window:SetTab("send"); Keys("A"); ns.window:SetCategory("types", true); Keys("RIGHT", "A") end,
	setname = function() ns.db.keyboard = true; ns.window:SetTab("send"); Keys("A"); ns.window:SetCategory("types", true); Find("Cloth"); Keys("A"); ns.window:SetCategory("items", true); Find("Moss Agate"); Keys("A"); ns.window:SetCategory("types", true); Find("Save as a set..."); Keys("A", "DOWN", "A", "DOWN") end,
	search = function() local saved = ns.db.mailboxes.Zarena.letters; ns.db.mailboxes = { ["Ashka Bankvault"] = { time = time() - 86400 * 3, class = "ROGUE", letters = CopyTable(saved) } }; ns.window:SetTab("search"); ns.db.keyboard = false; Keys("A"); M.Type("cloth"); Keys("A") end,
	searchkeys = function() ns.db.keyboard = true; ns.window:SetTab("search"); Keys("A"); for _, k in ipairs({ "RIGHT", "RIGHT", "A" }) do M.Press(k) end end,
	note = function() ns.db.notes = { ["ashka bankvault"] = { name = "Ashka Bankvault", text = "Holds the cloth and the gems" } }; ns.db.met = { { name = "Torga", class = "MAGE", level = 22, how = "group", time = time(), faction = UnitFactionGroup("player"), realm = GetRealmName() }, { name = "Whispy", class = "PRIEST", level = 31, how = "whisper", time = time() - 90000, faction = UnitFactionGroup("player"), realm = GetRealmName() } }; ns.window:SetTab("send"); ns.window:SetCategory("to", true); Keys("LEFT", "RIGHT", "LEFT", "RIGHT") end,
	letternote = function() ns.db.notes = { ["sela dawnwhisper"] = { name = "Sela Dawnwhisper", text = "Makes bags, wants the cloth" } }; ns.window:SetCategory("people", true); Keys("DOWN") end,
	goes = function() ns.window:SetTab("send"); Keys("A"); ns.window:SetCategory("types", true); Find("Cloth"); Keys("Y", "A"); ns.window:SetCategory("types", true); Keys("A") end,
	goesask = function() ns.window:SetTab("send"); Keys("A"); ns.window:SetCategory("types", true); Find("Cloth"); Keys("Y") end,
	functions3 = function() ns.Options:Open("mail"); for _ = 1, 9 do Keys("DOWN") end end,
	requests = function() local items = {}; ns.window:Hide(); M.Talk(); items = ns.db.carried[ns.People:Me()].items; ns.db.carried = { ["Ashka Bankvault"] = { time = time(), items = CopyTable(items) }, Quillen = { time = time(), items = { CopyTable(items[1]), CopyTable(items[5]), CopyTable(items[7]) } } }; ns.window:SetTab("requests"); Find("Moss Agate"); Keys("A", "A"); Find("Silk Cloth"); if mode2 then Keys("A") end end,
	tosend = function() ns.db.asked = {}; ns.window:Hide(); local list = ns.db.carried[ns.People:Me()].items; for i, at in ipairs({ 7, 8, 13, 3 }) do ns.db.asked[i] = { by = i < 4 and "Quillen" or "Mossbeard", faction = "Horde", realm = GetRealmName(), time = time() - 7000, count = i == 3 and 500 or i * 2, item = list[at] } end; M.Talk(); ns.window:SetTab("requests") end,
	functions4 = function() ns.Options:Open("mail"); for _ = 1, 10 do Keys("DOWN") end end,
	posty = function() M.Posty({ "Torvald" }); local db = PostyForever.db; db.global.Notes = { torvald = "Main" }; db.global.QuickRecipients.pinned = { "Ashka Bankvault|ROGUE" }; db.profile.BlackBook.contacts = { "Hulda", "Orrin" }; M.titles = { Posty_Forever = "Posty (Forever)" }; ns.Options:Open("others"); Keys("DOWN", "A", "A") end,
	usetextdialog = function() ns.window:SetCategory("people", true); Keys("A", "DOWN", "RIGHT", "RIGHT", "RIGHT", "A"); end,
	friendowner = function() IsInGuild = function() return false end; local t = time(); ns.db.friendChars = { a = { name = "Brakka Stonehoof", class = "SHAMAN", level = 14, faction = "Horde", seen = t }, b = { name = "Miri Ashfall", class = "MAGE", level = 9, faction = "Horde", seen = t - 9 }, c = { name = "Elwin Brightoak", class = "PRIEST", level = 11, faction = "Alliance", seen = t } }; BNGetNumFriends = function() return 6 end; C_BattleNet = { GetFriendAccountInfo = function() return { accountName = "Jamie", gameAccountInfo = { isOnline = true, characterName = "Miri Ashfall", clientProgram = "WoW", factionName = "Horde" } } end }; ns.db.friendOwners = true; ns.Friends:Scan(); ns.window:SetTab("send"); local flow = ns.Send:Fill("to").flow; for i = 1, 60 do local w = flow:Item(); if w and w.name == "Miri Ashfall" then break end; Keys(({ "RIGHT", "RIGHT", "LEFT", "DOWN" })[i % 4 + 1]) end end,
	friends = function() IsInGuild = function() return false end; local t = time(); ns.db.friendChars = { a = { name = "Brakka Stonehoof", class = "SHAMAN", level = 14, faction = "Horde", seen = t }, b = { name = "Miri Ashfall", class = "MAGE", level = 9, faction = "Horde", seen = t - 9 }, c = { name = "Elwin Brightoak", class = "PRIEST", level = 11, faction = "Alliance", seen = t } }; BNGetNumFriends = function() return 6 end; C_BattleNet = { GetFriendAccountInfo = function() return {} end }; ns.Friends:Scan(); ns.window:SetTab("send"); local flow = ns.Send:Fill("to").flow; for i = 1, 60 do local w = flow:Item(); if w and w.name == "Elwin Brightoak" then break end; Keys(({ "RIGHT", "RIGHT", "LEFT", "DOWN" })[i % 4 + 1]) end end,
	inboxlink = function() ns.window:SetCategory("people", true); Keys("A", "RIGHT") end,
	usetext = function() ns.window:SetCategory("people", true); Keys("A", "DOWN", "RIGHT", "RIGHT", "RIGHT", "A"); Keys("X") end,
	usetextask = function() ns.window:SetCategory("people", true); Keys("A", "DOWN", "RIGHT", "RIGHT", "RIGHT") end,
	stick = function() local kinds = { "MAGE", "DRUID", "ROGUE", "PRIEST", "HUNTER", "WARLOCK" }; M.guild = {}; for i, n in ipairs({ "Aldra", "Bromm", "Cerise", "Dorrin", "Elmra", "Fenwick", "Gorlan", "Hesper", "Isolde", "Jarrik", "Kaela", "Lorcan" }) do for j, e in ipairs({ "", "th", "wyn", "dor", "ia", "ax", "mir" }) do table.insert(M.guild, { n .. e, 10 + i * j % 50, kinds[(i + j) % 6 + 1], j % 2 == 0 }) end end; ns.window:SetTab("send"); M.Stick(0, nil, 1); M.Stick(0); M.Wait(.1) end,
	stickitems = function() ns.window:SetTab("send"); Keys("A"); ns.window:SetCategory("items", true); M.Stick(-1); M.Stick(0); M.Wait(.1) end,
	never = function() ns.window:SetTab("send"); Keys("A"); ns.window:SetCategory("types", true); for _ = 1, 4 do Keys("DOWN") end; Find("Never attach..."); Keys("A"); Find("Silk Cloth"); Keys("A") end,
	together = function() local e = {}; for i, x in ipairs({ { "Zarena", "Ashka Bankvault", "Cloth for the bank", 40 }, { "Quillen", "Mossbeard", "Ore", 42 }, { "Ashka Bankvault", "Zarena", "Gems", 48 }, { "Mossbeard", "Hulda", "Thanks for the run!", nil } }) do e[i] = { type = "sent", time = time() - i * 40000, from = x[1], who = x[2], subject = x[3], money = i == 4 and 20000 or 0, cod = 0, items = x[4] and { { name = M.items[x[4]].name, icon = x[4], count = 12, itemID = x[4], quality = M.items[x[4]].quality } } or {}, body = i == 4 and "You were great, see you soon." or nil } end; ns.Sent:Merge(e); ns.window:SetTab("history"); ns.window:SetCategory("together", true); Keys("DOWN") end,
	functions5 = function() ns.Options:Open("mail"); for _ = 1, 16 do Keys("DOWN") end end,
	tickedback = function() ns.window:SetCategory("cod", true); Keys("Y"); ns.window:SetCategory("people", true); Keys("Y"); ns.window:SetCategory("all"); Keys("UP") end,
	forward = function() ns.window:SetCategory("people", true); Keys("DOWN", "A", "DOWN", "RIGHT", "RIGHT") end,
	characters = function() local now = time(); local saved = ns.db.mailboxes.Zarena.letters; local function Pick(...) local l = {}; for _, i in ipairs({ ... }) do l[#l + 1] = saved[i] end return l end
		ns.db.mailboxes = { ["Ashka Bankvault"] = { time = now - 86400 * 3, class = "ROGUE", letters = Pick(16, 12, 10, 15) }, Mossbeard = { time = now - 86400 * 9, class = "WARRIOR", letters = Pick(1, 2, 13) }, Quillen = { time = now - 3600, class = "HUNTER", letters = Pick(17, 11) } }
		ns.window:SetTab("characters"); if mode2 then Keys("DOWN") else Keys("RIGHT", "DOWN") end end,
	functions = function() local all = {}; for n in pairs(ns.db.people) do all[#all + 1] = n end; M.Posty(all); M.loaded.Syndicator = true; M.titles = { Posty_Forever = "Posty (Forever)" }; ns.Options:Open("mail") end,
	functions2 = function() local all = {}; for n in pairs(ns.db.people) do all[#all + 1] = n end; M.Posty(all); M.loaded.Syndicator = true; M.titles = { Posty_Forever = "Posty (Forever)" }; ns.Options:Open("mail"); Keys("DOWN", "DOWN") end,
	options = function() ns.Options:Open("mail") end,
}
assert(MODES[mode], "no mode " .. tostring(mode))()
M.Wait(.3)
local out = {}
local function css(c) return ("rgba(%d,%d,%d,%.2f)"):format(c[1] * 255, c[2] * 255, c[3] * 255, c[4] or 1) end
local coin = { gold = "#ffd100", silver = "#c7c7cf", copper = "#d0803f" }
local function rich(t)
	t = t:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub("|T(%w+):.-|t", function(n) return ("<i style='display:inline-block;width:.75em;height:.75em;border-radius:50%%;margin:0 .15em;background:%s'></i>"):format(coin[n] or "#888") end)
	return (t:gsub("|cff(%x%x%x%x%x%x)", "<span style='color:#%1'>"):gsub("|r", "</span>"):gsub("\n", "<br>"))
end
local rank = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
local hues = { [0] = 200, 15, 210, 280, 30, 130, 45, 300, 180, 330, 60 }
for _, r in ipairs(M.regions) do
	if (r.kind == "Texture" or r.kind == "FontString" or r.kind == "EditBox") and r:IsVisible() then
		local l, b, w, h = r:Rect()
		local up = r.parent
		while l and up do -- a scroll frame hides what sticks out of it
			if up.kind == "ScrollFrame" then local _, sb, _, sh = up:Rect(); if b < sb - 1 or b + h > sb + sh + 1 then l = nil end end
			up = up.parent
		end
		if l then
			local z = (r.level or 0) * 10 + (rank[r.layer] or 3); local pos = ("position:absolute;left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;z-index:%d;opacity:%s;"):format(l, 900 - b - h, w, h, z, r.parent.alpha)
			local ps = r.kind == "Texture" and type(r.tex) == "string" and r.tex:match("^atlas:gamepad%-ps%-(.-)%-normal")
			local coins = r.kind == "Texture" and type(r.tex) == "string" and r.tex:match("UI%-(%a+)Icon")
			if ps then
				local face = ({ buttoncrox = { "&#10005;", "#8fb4ff" }, buttoncircle = { "&#9675;", "#ff8a8a" }, buttonsquare = { "&#9633;", "#f0a0d8" }, buttontriangle = { "&#9651;", "#7fe0b8" }, triggerl1 = { "L1" }, triggerr1 = { "R1" }, triggerl2 = { "L2" }, triggerr2 = { "R2" }, stickl3 = { "L3" }, stickr3 = { "R3" }, ["stickr-leftright"] = { "&#8596;" }, ["stickr-updown"] = { "&#8597;" }, menu = { "&#9776;" }, touchpad = { "&#9645;" }, dpadup = { "&#9650;" }, dpaddown = { "&#9660;" }, dpadleft = { "&#9664;" }, dpadright = { "&#9654;" } })[ps] or { ps }
				out[#out + 1] = ("<div style='%sbackground:#20242c;box-shadow:0 0 0 1px #5a6270;border-radius:%s;color:%s;font:700 %.1fpx/1 \"DejaVu Sans\",sans-serif;display:flex;align-items:center;justify-content:center'>%s</div>"):format(pos, ps:find("trigger") and "5px" or "50%", face[2] or "#e8e8ee", h * (face[2] and .62 or .46), face[1])
			elseif coins then out[#out + 1] = ("<div style='%sborder-radius:50%%;background:%s'></div>"):format(pos, coin[coins:lower()])
			elseif r.kind == "Texture" and r.fill4 then out[#out + 1] = ("<div style='%sbackground:%s'></div>"):format(pos, css(r.fill4))
			elseif r.kind == "Texture" and r.tex then
				local label, hue = "", 210
				if type(r.tex) == "number" and M.items[r.tex] then label = M.items[r.tex].name:gsub("%l+", ""):gsub("[%s:]", ""):sub(1, 3); hue = hues[M.items[r.tex].class] or (r.tex * 47 % 360) end
				if type(r.tex) == "string" and r.tex:find("Coin") then hue, label = 45, "$" elseif type(r.tex) == "string" and r.tex:find("Letter") then hue, label = 30, "@" end
				local v = r.vertex or { 1, 1, 1 }
				out[#out + 1] = ("<div style='%sbackground:linear-gradient(145deg,hsl(%d,38%%,42%%),hsl(%d,45%%,20%%));filter:brightness(%.2f) saturate(%s);color:#ffffffb0;display:flex;align-items:center;justify-content:center;font:600 %dpx sans-serif;%s'>%s</div>"):format(pos, hue, hue, (v[1] + v[2] + v[3]) / 3, r.desat and "0" or "1", h * .28, v[2] < v[1] and "box-shadow:inset 0 0 0 99px #ff202060;" or "", label)
			elseif r.kind ~= "Texture" and r.text ~= "" then
				local j = r.justify or (r.w > 0 and "CENTER" or "LEFT"); local s = r:GetEffectiveScale()
				out[#out + 1] = ("<div style='%swhite-space:%s;color:%s;font:%.1fpx/1.2 \"Trebuchet MS\",\"DejaVu Sans Condensed\",sans-serif;display:flex;align-items:%s;justify-content:%s;text-align:%s;%s'><span>%s</span></div>"):format(pos, r.w > 0 and not r.noWrap and "normal" or "nowrap", css(r.color4), r.size * s, r.kind == "EditBox" and h > 60 and "flex-start" or "center", j == "LEFT" and "flex-start" or j == "RIGHT" and "flex-end" or "center", j:lower(), r.noShadow and "" or "text-shadow:1px 1px 1px #000", rich(r.text))
			end
		end
	end
end
local l, b, w, h = ns.window:Rect()
print(("<!doctype html><meta charset=utf8><body style='margin:0;background:#2a221b;overflow:hidden'><div style='position:absolute;left:%.1fpx;top:%.1fpx'>"):format(20 - l, 20 - (900 - b - h)) .. table.concat(out, "\n") .. "</div>")
