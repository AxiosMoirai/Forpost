-- Takes the place of the game's mail window, and gives it back when it should not.
local ADDON, ns = ...

local window = ns.window

-- The game opens its own mail window and the bags, and ours comes up in its place while the game's is made invisible.
-- It must stay open: closing it ends the visit. In the gamepad UI the bags must open like this too. Opening them also
-- hands them the controller, and the game blocks that ("Interface action failed because of an AddOn") when an addon's
-- code sets it off. For the same reason nothing here may write to the game's windows or call their Lua: only change how
-- they look.
local TINY = 0.001
local rival -- another addon that shows a mail window of its own

local function Wanted()
	return ns.db.enabled and not ns.failed and not rival
end

-- In the gamepad UI a bar of button hints hangs under the game's window. The game sizes it by measuring its texts, which
-- come out far too wide inside a tiny window. So that bar keeps its real size, and is only invisible.
local bar

local function KeepBarSize(on)
	local footer = MailFrame.footer
	local legend = on and type(footer) == "table" and footer.inputLegend or bar
	if legend then
		legend:SetIgnoreParentScale(on)
		legend:SetScale(on and MailFrame:GetEffectiveScale() or 1)
		bar = on and legend or nil
	end
end

-- A bar that was measured wrong all the same (the game has another one, for when the bags have the controller) stays
-- out of sight until the game measures it again, which it does with the next move.
local wide, watched = {}, 0
local barWatch = CreateFrame("Frame")
barWatch:Hide()
barWatch:SetScript("OnUpdate", function(self, elapsed)
	watched = watched + elapsed
	for _, child in ipairs({ MailFrame:GetChildren() }) do
		if type(child.promptContainerFrame) == "table" and child:GetWidth() > UIParent:GetWidth() then
			wide[child] = true
			child:SetAlpha(0)
		end
	end
	for legend in pairs(wide) do
		if legend:GetWidth() <= UIParent:GetWidth() then
			wide[legend] = nil
			legend:SetAlpha(1)
		end
	end
	if watched > 1 and not next(wide) then
		self:Hide()
	end
end)

local function Cover()
	if MailFrame:GetScale() > TINY * 2 then
		ns.gameScale = MailFrame:GetScale()
		KeepBarSize(true)
		MailFrame:SetScale(TINY) -- so small that the mouse can't touch it either
	end
	if MailFrame:GetAlpha() > 0 then
		MailFrame:SetAlpha(0)
	end
end

local function Uncover()
	if ns.gameScale then
		MailFrame:SetScale(ns.gameScale)
		MailFrame:SetAlpha(1)
		ns.gameScale = nil
		KeepBarSize(false)
		watched = 0
		barWatch:Show()
		barWatch:GetScript("OnUpdate")(barWatch, 0) -- before this frame is drawn
	end
end

-- True when ours opened. If it can't, the mailbox still has to work, so the caller brings back the game's window.
local function Open()
	local ok, problem = pcall(window.Open, window)
	if not ok then
		ns.failed = true -- no more tries until /reload
		window:Hide()
		ns:Print("could not open, so the game's own mail window is back until you /reload.")
		geterrorhandler()(problem)
	end
	return ok
end

local function GameShown()
	if Wanted() then
		Cover()
		if not Open() then
			Uncover()
		end
	end
end

local function GameHidden()
	window:Hide()
	Uncover()
end

-- The game's cursor picks a button in its hidden window, and with it a tooltip.
local function HideStrayTooltip()
	local owner = ns.gameScale and GameTooltip:IsShown() and GameTooltip:GetOwner()
	for _ = 1, 8 do
		if not owner then
			return
		elseif owner == MailFrame then
			GameTooltip:Hide()
			return
		end
		owner = owner.GetParent and owner:GetParent()
	end
end

---------------------------------------------------------------------------------------------------------------
-- Going back and forth between the two windows, also in the middle of a visit
---------------------------------------------------------------------------------------------------------------

local back -- the button on the game's window that brings ours back

-- It stands on the top edge of the game's window, where the D-pad finds it by itself: up from the first letters.
local function MakeBackButton()
	back = CreateFrame("Button", "ForpostBackButton", MailFrame, "UIPanelButtonTemplate")
	back:SetSize(120, 24)
	back:SetPoint("BOTTOMRIGHT", MailFrame, "TOPRIGHT", -11, 0)
	back:SetText("Forpost")
	back:SetScript("OnClick", function() ns:SetEnabled(true) end)
	back:SetShown(not ns.db.enabled)
end

-- Which window the mailbox uses from now on. It is remembered.
function ns:SetEnabled(on)
	self.db.enabled = on
	if back then
		back:SetShown(not on)
	end
	if on then
		if MailFrame:IsShown() and not window:IsShown() then
			GameShown()
		end
	elseif window:IsShown() then
		self.switching = true -- the visit goes on
		window:Hide()
		self.switching = nil
		Uncover()
	end
end

local function TakePlace()
	MakeBackButton()
	MailFrame:HookScript("OnShow", GameShown)
	MailFrame:HookScript("OnHide", GameHidden)
	GameTooltip:HookScript("OnShow", HideStrayTooltip)
	window:HookScript("OnUpdate", function()
		if ns.gameScale then
			Cover() -- another addon may bring it back
			HideStrayTooltip()
		end
	end)
end

---------------------------------------------------------------------------------------------------------------
-- Ways to the options without a mailbox: a button on the edge of the minimap, the game's list of addons there,
-- and chat commands.
---------------------------------------------------------------------------------------------------------------

local ICON = "Interface\\Icons\\INV_Letter_15"
local button

local function Tooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	GameTooltip:SetText("Forpost")
	GameTooltip:AddLine("Click for options", 1, 1, 1)
	if owner == button then
		GameTooltip:AddLine("Drag to move this button", 1, 1, 1)
	end
	GameTooltip:Show()
end

local function OnEdge()
	local angle = math.rad(ns.db.minimapAngle)
	local x, y = math.cos(angle), math.sin(angle)
	local shape = GetMinimapShape and GetMinimapShape() or "ROUND" -- set by addons that make it square
	if shape ~= "ROUND" then
		local most = math.max(math.abs(x), math.abs(y))
		x, y = x / most, y / most
	end
	button:SetPoint("CENTER", Minimap, "CENTER", x * (Minimap:GetWidth() / 2 + 6), y * (Minimap:GetHeight() / 2 + 6))
end

local function Drag()
	local x, y = GetCursorPosition()
	local mapX, mapY = Minimap:GetCenter()
	local scale = Minimap:GetEffectiveScale()
	ns.db.minimapAngle = math.deg(math.atan2(y / scale - mapY, x / scale - mapX)) % 360
	OnEdge()
end

local function MakeButton()
	button = CreateFrame("Button", "ForpostMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local back = button:CreateTexture(nil, "BACKGROUND")
	back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	back:SetSize(24, 24)
	back:SetPoint("CENTER")
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ICON)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	icon:SetSize(18, 18)
	icon:SetPoint("CENTER")
	local edge = button:CreateTexture(nil, "OVERLAY")
	edge:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	edge:SetSize(50, 50)
	edge:SetPoint("TOPLEFT")
	button:SetScript("OnEnter", Tooltip)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button:SetScript("OnClick", function()
		GameTooltip:Hide()
		ns.Options:Toggle()
	end)
	button:SetScript("OnDragStart", function(self)
		GameTooltip:Hide()
		self:SetScript("OnUpdate", Drag)
	end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	Minimap:HookScript("OnSizeChanged", OnEdge)
end

-- Shows or hides it, as set in Options.
function ns:PlaceMinimapButton()
	local show = ns.db.minimap and not AxiosMoiraiShared:HidesButtons()
	if show and not button then
		MakeButton()
	end
	if button then
		button:SetShown(show)
		OnEdge()
	end
end

local function JoinAddonList()
	if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
		AddonCompartmentFrame:RegisterAddon({
			text = "Forpost", icon = ICON,
			func = function() ns.Options:Toggle() end,
			funcOnEnter = Tooltip,
			funcOnLeave = function() GameTooltip:Hide() end,
		})
	end
end

-- /fp is short enough that another addon may want it. Then it stays theirs.
local function ShortCommand()
	for name, value in pairs(_G) do
		if type(name) == "string" and name:find("^SLASH_") and type(value) == "string" and value:lower() == "/fp" then
			return
		end
	end
	SLASH_FORPOST2 = "/fp"
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" and name == ADDON then
		ns:LoadSettings()
	elseif event == "PLAYER_LOGIN" then
		ns.Theme:Apply()
		ns:PlaceMinimapButton()
		JoinAddonList()
		ShortCommand()
		rival = ns.MailPartners:KnownWindow()
		if rival then
			ns:Print("is waiting, because " .. rival .. " also replaces the mail window. Turn it off in the AddOns list and /reload to use Forpost.")
			return
		end
		TakePlace()
	end
end)

SLASH_FORPOST1 = "/forpost"
SlashCmdList.FORPOST = function(text)
	text = strtrim(text or ""):lower()
	if text == "off" or text == "on" then
		ns:SetEnabled(text == "on")
		ns:Print(text == "on" and "is on. The mailbox opens in Forpost."
			or "is off. The mailbox uses the game's own window. /forpost on, or the button on that window, brings it back.")
	elseif text == "reset" then
		ns.db.point, ns.db.scale = nil, 1
		if window:IsShown() then
			window:Place()
		end
		ns:Print("window position and size are reset.")
	elseif text == "log" then
		ns:ShowSteps()
	elseif text == "" or text == "options" then
		ns.Options:Toggle()
	else
		ns:Print("/forpost opens the options. Also: /forpost on, /forpost off, /forpost reset, /forpost log.")
	end
end
