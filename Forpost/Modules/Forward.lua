-- Sending a letter on to someone else. The game can't do that, so what is in it goes to your bags first and from there
-- on a new letter, with the same words. You choose who it goes to and send it yourself.
local ADDON, ns = ...

local Mail, Draft, Items, Taker = ns.Mail, ns.Draft, ns.Items, ns.Taker

local Forward = {}
ns.Forward = Forward

local PREFIX = "FW:"
local PATIENCE = 3 -- seconds for the bags to show what came out of the letter

local job -- { id, subject, body, before, items, money, count, started }

-- Cuts a text to what a letter holds, never in the middle of a sign of several bytes.
local function Fit(text, most)
	if #text > most then
		text = text:sub(1, most):gsub("[\194-\244][\128-\191]*$", "")
	end
	return text
end

Forward.Fit = Fit

function Forward:Can(letter)
	return ns.db.forward and letter.cod == 0 and not letter.gm and (Mail.IsFull(letter) or letter.kind == "people")
end

-- The bags as they are: what is in each place, and how many there are of each item.
local function Look()
	local places, counts = {}, {}
	for _, item in ipairs(Items.Bags()) do
		places[item.key] = item.itemID .. "x" .. item.count
		counts[item.itemID] = (counts[item.itemID] or 0) + item.count
	end
	return places, counts
end

-- Puts back on a letter what came out of the other one: stacks that are new in the bags first, and part of a stack when it
-- was added to one you already had.
local function Attach(done)
	local wanted, order = {}, {}
	for _, item in ipairs(done.items) do
		local key = item.link or item.itemID
		if not wanted[key] then
			wanted[key] = { item = item, count = 0 }
			order[#order + 1] = wanted[key]
		end
		wanted[key].count = wanted[key].count + item.count
	end
	local missing = {}
	for _, want in ipairs(order) do
		local stacks = {}
		for _, item in ipairs(Items.Bags()) do
			if not item.locked and item.itemID == want.item.itemID and (item.link == want.item.link or not want.item.link) then
				item.new = done.before[item.key] ~= item.itemID .. "x" .. item.count
				stacks[#stacks + 1] = item
			end
		end
		table.sort(stacks, function(a, b)
			if a.new ~= b.new then
				return a.new
			elseif a.count ~= b.count then
				return a.count > b.count
			end
			return a.key < b.key
		end)
		local left = Draft:AddAmount(stacks, want.count)
		if left > 0 then
			missing[#missing + 1] = want.item.name .. (left > 1 and " x" .. left or "")
		end
	end
	if missing[1] then
		ns:Print("couldn't put this on the new letter, it is in your bags: " .. table.concat(missing, ", ") .. ".")
	end
end

local function Write()
	local done = job
	job = nil
	Draft.to, Draft.subject, Draft.body, Draft.money, Draft.cod = "", done.subject, done.body, done.money, false
	Draft.forwards = done.emptied and { id = done.id, words = done.words } or nil
	ns:Step("Forward: wrote the new letter")
	ns.window:SetTab("send") -- opens at the name, because there is none yet
	Attach(done)
	if #done.items < done.count then
		ns:Print("not everything came out of the letter. The rest is still in it.")
	end
	ns:Fire("DRAFT_CHANGED")
end

-- The bags can hear of new items a moment after the mailbox does.
local waiter = CreateFrame("Frame")
waiter:Hide()
waiter:SetScript("OnUpdate", function(self)
	local here = true
	if job then
		local _, counts = Look()
		for id, count in pairs(job.expect) do
			here = here and (counts[id] or 0) >= count
		end
	end
	if not job or here or GetTime() > job.till then
		self:Hide()
		if job then
			Write()
		end
	end
end)

local function Begin(letter)
	if Taker:IsRunning() or ns.Returner:IsRunning() then
		return
	end
	letter = Mail:Find(letter.id)
	if not letter then
		return
	end
	-- A letter from the auction house is about an item, so the new one is simply called like that item.
	local subject = letter.about or letter.subject:sub(1, #PREFIX) == PREFIX and letter.subject or PREFIX .. " " .. letter.subject
	job = { id = letter.id, subject = Fit(subject, 64), body = Mail:Bill(letter) and "" or Fit(Mail:Body(letter), 500), items = {}, money = 0, count = #letter.items }
	job.before, job.had = Look()
	job.words, job.emptied = Mail:Body(letter), Mail.IsFull(letter)
	ns:Step("Forward: began")
	if not Mail.IsFull(letter) then
		Write()
		return
	end
	Taker:Start({ letter })
	if not Taker:IsRunning() then
		job = nil -- another addon is at it, and the player was told
	end
end

function Forward:Start(letter)
	if Draft:Attached()[1] or Draft:Queued() > 0 then
		UIErrorsFrame:AddMessage("There are items on the letter you are writing. Send it or take them off first.", 1, 0.1, 0.1)
		return
	elseif Taker:IsRunning() or ns.Returner:IsRunning() then
		return
	elseif #letter.items > Items.FreeSlots() - (ns.db.keepFree or 0) then
		UIErrorsFrame:AddMessage("Forwarding needs room in your bags for what is in the letter.", 1, 0.1, 0.1)
		return
	elseif not Mail.IsFull(letter) then
		Begin(letter)
		return
	end
	local what = {}
	if letter.items[1] then
		what[1] = #letter.items == 1 and "1 item" or #letter.items .. " items"
	end
	if letter.money > 0 then
		what[#what + 1] = ns.UI.Money(letter.money)
	end
	ns.Confirm:Ask({ title = "Forward this letter?", text = table.concat(what, " and ") .. " will go to your bags and then on a new letter. You choose who gets it.",
		{ "A", "Forward", function() Begin(letter) end } })
end

ns:On("TOOK", function(letter, item, copper)
	if job and job.id == letter.id then
		job.money = job.money + copper
		if item then
			table.insert(job.items, item)
		end
	end
end)

ns:On("TAKING", function()
	if not job or Taker:IsRunning() or job.till then
		return
	elseif job.money == 0 and not job.items[1] then
		job = nil -- nothing came out
		return
	end
	job.expect, job.till = {}, GetTime() + PATIENCE
	for _, item in ipairs(job.items) do
		job.expect[item.itemID] = (job.expect[item.itemID] or job.had[item.itemID] or 0) + item.count
	end
	waiter:Show()
end)

-- The new letter is out. When everything that was written went along, the emptied one has nothing left to tell.
ns:On("SENT", function(letter)
	local old = letter.forwards
	if old and ns.db.clearEmpty and letter.body == old.words then
		Mail:PassedOn(old.id, old.words)
	end
end)

ns:On("WINDOW_HIDDEN", function() job = nil end)
