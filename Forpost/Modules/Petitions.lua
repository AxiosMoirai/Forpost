-- Keeps guild charters that others ask you to sign away while a mailbox is open. Nothing is saved for this: a /reload puts
-- the game's window back by itself.
local ADDON, ns = ...

ns.defaults.blockPetitions = false

local blocking = false
local told -- once per visit

local function Block()
	if not blocking and ns.Options:Value("blockPetitions") and PetitionFrame and PetitionFrame:IsEventRegistered("PETITION_SHOW") then
		PetitionFrame:UnregisterEvent("PETITION_SHOW")
		blocking, told = true, false
	end
end

local function Restore()
	if blocking then
		PetitionFrame:RegisterEvent("PETITION_SHOW")
		blocking = false
	end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "PLAYER_LEAVING_WORLD", "PETITION_SHOW" }) do
	pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, kind)
	if event == "PETITION_SHOW" then
		if blocking then
			if ClosePetition then
				ClosePetition()
			end
			if not told then
				told = true
				ns:Print("kept a guild charter away while you are at the mailbox.")
			end
		end
	elseif event == "PLAYER_LEAVING_WORLD" then
		Restore()
	elseif kind == Enum.PlayerInteractionType.MailInfo then
		if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
			Block()
		else
			Restore()
		end
	end
end)

-- Turned on or off in Options while a mailbox is open.
function ns:PetitionsChanged()
	if ns.Options:Value("blockPetitions") and C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.MailInfo) then
		Block()
	else
		Restore()
	end
end
