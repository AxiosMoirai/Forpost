-- What this addon passes to Shared.lua, so that all our addons can have one page for their settings.
local ADDON, ns = ...

local Shared = AxiosMoiraiShared

Shared:Register({
	key = ADDON, name = "Forpost", order = 2, icon = "Interface\\Icons\\INV_Letter_15",
	kit = ns, -- UI, Theme, Skin, Borders, Input, Hints, window and db: the shared page is drawn with these
	profile = ns.Profile,

	-- For the first time: where its settings were until now.
	settings = function() -- with an older Forvender it showed that one's look until now
		return ns.db.follow and ns:HasForvender() and ForvenderDB or ForpostDB
	end,
	-- Somebody chose before: its own look, or the one of Forvender.
	decided = function(settings) return settings.follow == false or ns:HasForvender() end,
	follows = function() return ns.db.follow end,
	follow = function(on) ns.db.follow = on end,
	changed = function() ns.Theme:Apply() end,

	inUse = function() return ns.window:IsShown() end,
	open = function() ns.Options:Toggle() end,
	wantsButton = function() return ns.db.minimap end,
	angle = function() return ns.db.minimapAngle end,
	placeButton = function() ns:PlaceMinimapButton() end,

	sections = function() return ns.Options:Sections() end,
	rows = function(section) return ns.Options:Rows(section) end,
	show = function(row) return ns.Options:Show(row) end,
	help = function(row, armed, done) return ns.Options:Help(row, armed, done) end,
	step = function(row, by)
		ns.Options:Step(row, by)
		ns.Theme:Apply() -- its own look, or the way back to the shared one
	end,
})

ns.window:HookScript("OnShow", function() Shared:Close() end)
