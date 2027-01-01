-- Shared namespace, a small event bus and saved settings.
local ADDON, ns = ...
Forpost = ns

ns.defaults = {
	enabled = true, -- false gives the game's own mail window back
	follow = true, -- use the look and the buttons that all our addons share, see Shared\Shared.lua
	theme = nil, -- a key from Themes.lua, or "mirror"; nil until one is picked, which means the first theme
	border = "theme", -- of the larger boxes: "theme", "line", "controller" (Controller Forever's) or a name from Borders.lua
	classLook = "own", -- whose look the class theme has: "own" (this character's class) or a class such as "DRUID"
	classColors = "forvender", -- "forvender" (our picks, see Theme.lua) or "blizzard" (the game's class colours)
	classArt = "soft", -- the talent page's picture behind the class theme: "soft", "strong" or "off"
	scale = 1,
	compare = true, -- show what you wear beside the window; the right stick button or Shift does it too
	view = "list", -- letters as "list" (with subjects and senders) or "grid" (tiles)
	bagView = "grid", -- the same for your bags on the Send tab
	order = "newest", -- letters: "newest", "expires", "sender" or "money"
	show = "all", -- letters: "all", "unread" or "full" (with something in them)
	bumpers = "tabs", -- what LB and RB change: "tabs" or "categories". The triggers do the other one
	buttons = "auto", -- pictures in the button hints: "auto" (the controller in use), "xbox", "playstation" or "generic"
	keepFree = 0, -- bag slots that stay empty when letters are emptied
	ask = "important", -- before sending: "important", "always" or "never"
	autoTake = "off", -- empty letters as the mailbox opens: "off", "sold" (money from auctions) or "all"
	recentNames = true, keepHistory = true, -- our list of recent names, and the History tab
	clearEmpty = true, -- delete a letter without words once we emptied it
	forward = true, returnTicked = true, elsewhere = true, -- forward button, "Return ticked", and mail on other characters
	-- What other addons bring, see "Other addons" in Options and MailPartners.lua.
	postyNames = true, profiteerNames = true, profiteerPicks = true, profiteerSend = true, profiteerCover = true,
	minimap = false, minimapAngle = 200, -- the button at the minimap, and where on its edge
	point = nil, -- { point, relativePoint, x, y } once the window has been moved
}
ns.db = CopyTable(ns.defaults) -- replaced by the saved table when it has loaded

-- What belongs to the whole account, whatever settings a character uses.
local ACCOUNT = { characters = true, people = true, recent = true, pinned = true, mailboxes = true, steps = true, seenDoing = true, sets = true, met = true, notes = true, goesTo = true, carried = true, asked = true,
	contacts = true, friendChars = true, sentMail = true, neverItems = true, tradeSetting = true, postyCopied = true }

-- The settings that are shared with our other addons. They live in AxiosMoiraiSharedDB while `follow` is on.
local LOOK = AxiosMoiraiShared.KEYS

local shared -- the saved table: the settings of every character without its own, and all of the above
local active -- the settings in use: `shared`, or this character's own
local me -- this character's key in shared.characters = { [key] = { on, settings } }

local function Use()
	local mine = shared.characters[me]
	active = shared
	if type(mine) == "table" and mine.on and type(mine.settings) == "table" then
		active = mine.settings
		for key in pairs(ns.defaults) do -- settings that a newer version added
			if active[key] == nil and not ACCOUNT[key] then
				active[key] = shared[key]
			end
		end
	end
end

-- Whether the vendor window of ours runs too, so that this one can look the same.
function ns:HasForvender()
	return type(Forvender) == "table" and type(Forvender.db) == "table" and type(Forvender.Theme) == "table"
end

-- Reading and writing ns.db goes to the right one of the two.
function ns:LoadSettings()
	AxiosMoiraiShared:Load()
	ForpostDB = type(ForpostDB) == "table" and ForpostDB or {}
	shared = ForpostDB
	-- Until 0.9.5 one switch, ownNames, stood for your characters and the recent names. Its choice goes on for the recent names.
	local function Rename(settings)
		if type(settings) == "table" and settings.ownNames ~= nil then
			settings.recentNames, settings.ownNames = settings.ownNames, nil
		end
	end
	Rename(shared)
	for _, who in pairs(type(shared.characters) == "table" and shared.characters or {}) do
		Rename(type(who) == "table" and who.settings)
	end
	for key, value in pairs(self.defaults) do
		if shared[key] == nil then
			shared[key] = value
		end
	end
	if type(shared.characters) ~= "table" then
		shared.characters = {}
	end
	me = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
	Use()
	self.db = setmetatable({}, {
		__index = function(_, key)
			if active.follow and (LOOK[key] or key == "color") then
				return AxiosMoiraiShared:Get(key)
			end
			return (ACCOUNT[key] and shared or active)[key]
		end,
		__newindex = function(_, key, value)
			if active.follow and LOOK[key] then
				AxiosMoiraiShared:Set(key, value)
			else
				(ACCOUNT[key] and shared or active)[key] = value
			end
		end,
	})
end

---------------------------------------------------------------------------------------------------------------
-- Settings of one character
---------------------------------------------------------------------------------------------------------------

local Profile = {}
ns.Profile = Profile

local function CopySettings(from)
	local copy = {}
	for key, value in pairs(from) do
		if not ACCOUNT[key] then
			copy[key] = type(value) == "table" and CopyTable(value) or value
		end
	end
	return copy
end

-- Runs a change of settings and then brings everything on screen in line with them.
local function Swap(change)
	local enabled = ns.db.enabled
	change()
	Use()
	ns.window:ForgetCompare()
	ns:PlaceMinimapButton()
	ns.Theme:Apply()
	if ns.db.enabled ~= enabled then
		ns:SetEnabled(ns.db.enabled) -- can close our window
	end
end

function Profile:IsOwn()
	return active ~= shared
end

-- Its own settings start as a copy of the shared ones. Going back to the shared ones keeps them for the next time.
function Profile:SetOwn(own)
	if own ~= self:IsOwn() then
		Swap(function()
			local mine = shared.characters[me]
			if type(mine) ~= "table" or type(mine.settings) ~= "table" then
				mine = { settings = CopySettings(shared) }
				shared.characters[me] = mine
			end
			mine.on = own
			AxiosMoiraiShared:ProfileSet(own)
		end)
	end
end

-- What this character can copy: the shared settings while it doesn't use them, and every other character that has, or
-- had, its own. Returns keys and names.
function Profile:Sources()
	local keys, names = {}, {}
	for key, character in pairs(shared.characters) do
		if key ~= me and type(character) == "table" and type(character.settings) == "table" then
			keys[#keys + 1] = key
		end
	end
	table.sort(keys)
	local realm = "-" .. (GetRealmName() or "?")
	for i, key in ipairs(keys) do
		names[i] = key:sub(-#realm) == realm and key:sub(1, -#realm - 1) or key
	end
	if self:IsOwn() then
		table.insert(keys, 1, "shared")
		table.insert(names, 1, "Shared settings")
	end
	return keys, names
end

-- Gives this character its own settings, copied from `key`. Which mail window is in use stays as it is.
function Profile:Copy(key)
	local from = key == "shared" and shared or shared.characters[key].settings
	Swap(function()
		local settings = CopySettings(from)
		settings.enabled = ns.db.enabled
		shared.characters[me] = { on = true, settings = settings }
		AxiosMoiraiShared:ProfileCopied(key)
	end)
end

local listeners = {}

function ns:On(event, fn)
	listeners[event] = listeners[event] or {}
	table.insert(listeners[event], fn)
end

function ns:Fire(event, ...)
	for _, fn in ipairs(listeners[event] or {}) do
		securecallfunction(fn, ...) -- one failing listener must not stop the rest
	end
end

---------------------------------------------------------------------------------------------------------------
-- A short diary for /forpost log: what this addon did and how long it took. It is saved, so it is still there after a /reload.
---------------------------------------------------------------------------------------------------------------

local KEPT = 60
ns.defaults.steps = {} -- { at, text, times, slowest = milliseconds, or nil while it hasn't come to its end }

function ns:Step(text)
	local steps = self.db.steps
	if not steps then
		return {}
	end
	local step = steps[#steps]
	if step and step.text == text and step.slowest then
		step.times = step.times + 1
	else
		step = { at = date("%H:%M:%S"), text = text, times = 1, slowest = 0 }
		steps[#steps + 1] = step
		if #steps > KEPT then
			table.remove(steps, 1)
		end
	end
	return step
end

-- Runs fn and writes down how long it took. When it never comes back, the diary says so.
function ns:Timed(text, fn, ...)
	local step, start = self:Step(text), debugprofilestop()
	local slowest = step.slowest or 0
	step.slowest = nil
	fn(...)
	step.slowest = math.max(slowest, debugprofilestop() - start)
end

function ns:ShowSteps()
	local steps = self.db.steps or {}
	self:Print("the last things it did, version " .. (C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?") .. ":")
	for i = math.max(1, #steps - 19), #steps do
		local step = steps[i]
		DEFAULT_CHAT_FRAME:AddMessage(("  %s  %s%s%s"):format(step.at, step.text, step.times > 1 and " x" .. step.times or "",
			not step.slowest and ", did not finish" or step.slowest >= 1 and (", %d ms"):format(step.slowest) or ""))
	end
	DEFAULT_CHAT_FRAME:AddMessage("  " .. self.People:Log())
	DEFAULT_CHAT_FRAME:AddMessage("  " .. self.Friends:Log())
end

function ns:Print(text)
	DEFAULT_CHAT_FRAME:AddMessage("|cffffd200Forpost|r: " .. text)
end
