-- Declines trade requests while a mailbox is open, with the game's own setting for that. The setting belongs to the player,
-- so it goes back to what it was: when the mailbox closes, when the game reloads or logs out, and, after a crash at a
-- mailbox, at the next login.
local ADDON, ns = ...

local CVAR = "BlockTrades"

ns.defaults.blockTrades = false
ns.defaults.tradeSetting = {} -- what the player's own setting was: [name] = "0" or "1", and last for whoever played last

local before -- the player's setting, while ours is in place

local function Read()
	local get = C_CVar and C_CVar.GetCVar or GetCVar
	local ok, value = pcall(get, CVAR)
	return ok and value or nil
end

local function Write(value)
	return pcall(C_CVar and C_CVar.SetCVar or SetCVar, CVAR, value)
end

local function Remember()
	local value, me = Read(), ns.People:Me()
	if value and me and not before then
		ns.db.tradeSetting[me], ns.db.tradeSetting.last = value, value
	end
end

local function Block()
	if before or not ns.Options:Value("blockTrades") then
		return
	end
	Remember()
	if Read() == "0" and Write("1") then
		before = "0"
	end
end

local function Restore()
	if before then
		Write(before)
		before = nil
	end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT" }) do
	events:RegisterEvent(event)
end
local begun
events:SetScript("OnEvent", function(_, event, kind)
	if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
		if kind == Enum.PlayerInteractionType.MailInfo then
			Block()
		end
	elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
		if kind == Enum.PlayerInteractionType.MailInfo then
			Restore()
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		-- Blocked now, although both this character and the one before it left it open: the game ended at a mailbox.
		local was = ns.db.tradeSetting
		if not begun and ns.db.blockTrades and Read() == "1" and was[ns.People:Me()] == "0" and was.last == "0" and Write("0") then
			ns:Print("trade requests were still being declined from your last visit to a mailbox. They come through again.")
		end
		begun = true
		Remember()
	else
		Restore()
		Remember()
	end
end)

-- Turned on or off in Options while a mailbox is open.
function ns:TradesChanged()
	if ns.Options:Value("blockTrades") and C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.MailInfo) then
		Block()
	else
		Restore()
	end
end
