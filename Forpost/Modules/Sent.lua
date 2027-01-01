-- What all your characters sent, in one list. The History tab shows it and the Search tab looks through it.
local ADDON, ns = ...

local Sent = {}
ns.Sent = Sent

Sent.MOST = 1000

ns.defaults.sentMail = {} -- { time, from, who, subject, body, money, cod, items }, the oldest first
ns.defaults.sentTogether = true

function Sent.IsOn()
	return ns.db.keepHistory and ns.db.sentTogether
end

local function Key(entry)
	return strlower((entry.from or "") .. "\n" .. entry.who .. "\n" .. (entry.subject or "") .. "\n" .. (entry.money or 0))
end

-- Adds entries that aren't there yet, and returns how many. Two addons can have written down the same letter, a moment apart.
function Sent:Merge(entries)
	local list, times, added = ns.db.sentMail, {}, 0
	for _, entry in ipairs(list) do
		local key = Key(entry)
		times[key] = times[key] or {}
		table.insert(times[key], entry.time)
	end
	for _, entry in ipairs(entries) do
		local key, known = Key(entry), false
		for _, at in ipairs(times[key] or {}) do
			known = known or math.abs(at - entry.time) <= 5
		end
		if not known then
			list[#list + 1] = entry
			added = added + 1
		end
	end
	if added > 0 then
		for i, entry in ipairs(list) do
			entry.n = i
		end
		table.sort(list, function(a, b)
			if a.time ~= b.time then
				return a.time < b.time
			end
			return a.n < b.n
		end)
		local over = #list - self.MOST
		if over > 0 then
			for i = 1, #list do
				list[i] = list[i + over]
			end
		end
		for _, entry in ipairs(list) do
			entry.n = nil
		end
	end
	return added
end

function Sent:Add(entry)
	local list = ns.db.sentMail
	list[#list + 1] = entry
	while #list > self.MOST do
		table.remove(list, 1)
	end
end

function Sent:Remove(entry)
	for i, other in ipairs(ns.db.sentMail) do
		if other == entry then
			table.remove(ns.db.sentMail, i)
			return
		end
	end
end

-- What this character had written down before there was a list for all of them.
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
	if type(ForpostLog) ~= "table" or type(ForpostLog.entries) ~= "table" or ForpostLog.shared then
		return
	end
	local mine = {}
	for _, entry in ipairs(ForpostLog.entries) do
		if entry.type == "sent" then
			mine[#mine + 1] = { type = "sent", time = entry.time, from = ns.People:Me(), who = entry.who, subject = entry.subject, money = entry.money, cod = entry.cod, items = CopyTable(entry.items) }
		end
	end
	Sent:Merge(mine)
	ForpostLog.shared = true
end)
