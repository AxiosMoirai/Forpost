-- Who of your characters makes something of a kind of material: each one's professions are written down when it logs in.
local ADDON, ns = ...

local Professions = {}
ns.Professions = Professions

ns.defaults.byProfession = true

-- What the types under Send are for, by the game's numbers of the professions. The key is the item subclass, as in Layout.MATERIALS.
local USES = {
	["type:5"] = { 197 }, -- cloth: tailoring
	["type:6"] = { 165 }, -- leather: leatherworking
	["type:7"] = { 164, 202 }, -- metal and stone: blacksmithing, engineering
	["type:9"] = { 171 }, -- herbs: alchemy
	["type:8"] = { 185 }, -- cooking
	["type:12"] = { 333 }, -- enchanting
	["type:1"] = { 202 }, -- parts: engineering
}

local function Remember()
	local me = ns.db.people[ns.People:Me() or ""]
	if not me or not GetProfessions or not GetProfessionInfo then
		return
	end
	local skills = {}
	for _, index in pairs({ GetProfessions() }) do
		local name, _, rank, _, _, _, line = GetProfessionInfo(index)
		if line and rank then
			skills[line] = { name = name, rank = rank }
		end
	end
	if next(skills) then -- right after logging in the game doesn't know yet
		me.skills = skills
	end
end

-- The other character with the highest skill for a type: name, profession, skill. Nil when nobody has one, or when it is
-- the one you play.
function Professions:Best(key)
	if not ns.db.byProfession or not USES[key] then
		return nil
	end
	local best
	local names = ns.People:Mine()
	for _, name in ipairs(names) do
		for _, line in ipairs(USES[key]) do
			local skill = (ns.db.people[name].skills or {})[line]
			if skill and (not best or skill.rank > best.skill.rank) then
				best = { name = name, skill = skill }
			end
		end
	end
	if best and best.name ~= ns.People:Me() then
		return best.name, best.skill.name, best.skill.rank
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("SKILL_LINES_CHANGED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function() pcall(Remember) end)
