-- An on-screen keyboard. The game has none, so without this a text box can't be filled with a controller.
-- It writes into a box of ours and never gives that box the keyboard focus, so every controller button stays with us.
-- Real keys work as well while it is up.
local ADDON, ns = ...

local UI, Theme, Kit = ns.UI, ns.Theme, ns.Kit

local Keyboard = {}
ns.Keyboard = Keyboard

ns.defaults.keyboard = true

Keyboard.HEIGHT = 212
local WIDTH, COLUMNS, STEP = 536, 10, 42

local PAGES = {
	{ name = "Letters", "1234567890", "qwertyuiop", "asdfghjkl'", "zxcvbnm,.?" },
	{ name = "Signs", "!@#$%^&*()", "-_=+[]{}/\\", ";:\"'<>~`!?", "€£§°«»¡¿…–" },
	{ name = "Accents", "àáâäãåæçèé", "êëìíîïñòóô", "õöøùúûüýÿß", "œ.,'-?!:;/" },
}
-- The wide keys at the bottom: name, how many columns, what they do.
local WIDE = {
	{ "Capitals", 2, "caps" }, { "Signs", 2, "page" }, { "Space", 2, "space" }, { "Delete", 2, "delete" }, { "Done", 2, "done" },
}

local function Characters(text) -- a character can be more than one byte
	local list = {}
	for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		list[#list + 1] = char
	end
	return list
end

for _, page in ipairs(PAGES) do
	for row = 1, 4 do
		page[row] = Characters(page[row])
	end
end

local function Upper(char)
	if #char == 1 then
		return char:upper()
	elseif char == "œ" then
		return "Œ"
	elseif char == "ÿ" then
		return "Ÿ"
	end
	local lead, tail = char:byte(1, 2)
	if lead == 195 and tail >= 160 and tail ~= 183 then -- à to þ sit 32 places after their capitals
		return string.char(lead, tail - 32)
	end
	return char
end

local root
local keys, wide = {}, {}
local on -- { box, most, names, lines, done, up }
local page, row, column = 1, 2, 1
local caps -- true or false once R3 was pressed, for the next letter; nil: decided by the text

local function Text()
	return on.box.edit:GetText()
end

-- Names and sentences begin with a capital.
local function Capital()
	if caps ~= nil then
		return caps
	end
	local text = Text()
	return text == "" or text:find("\n$") ~= nil or on.names and text:find("[ %-]$") ~= nil or on.lines and text:find("[%.%?!] $") ~= nil or false
end

local function WideAt(at)
	local from = 1
	for i, info in ipairs(WIDE) do
		if at < from + info[2] then
			return i
		end
		from = from + info[2]
	end
	return #WIDE
end

local function Draw()
	local big = Capital()
	for r = 1, 4 do
		for c = 1, COLUMNS do
			local key, char = keys[r][c], PAGES[page][r][c]
			key.char = char
			key.text:SetText(char and (big and Upper(char) or char) or "")
			key.ring:SetShown(r == row and c == column)
		end
	end
	for i, key in ipairs(wide) do
		key.ring:SetShown(row == 5 and WideAt(column) == i)
		key.text:SetText(WIDE[i][3] == "page" and PAGES[page % #PAGES + 1].name or WIDE[i][1])
		key.text:SetThemeColor(WIDE[i][3] == "caps" and big and "accent" or "text")
	end
end

local function Put(char)
	if #Characters(Text()) < on.most then
		on.box:Type(Text() .. char)
	end
	caps = nil
	Draw()
end

local function Delete()
	local list = Characters(Text())
	list[#list] = nil
	on.box:Type(table.concat(list))
	caps = nil
	Draw()
end

local function Turn()
	page = page % #PAGES + 1
	Draw()
end

local function Shift()
	caps = not Capital()
	Draw()
end

local function Done()
	local done = on.done
	Keyboard:Close()
	if done then
		done()
	end
end

local ACTS = { caps = Shift, page = Turn, space = function() Put(" ") end, delete = Delete, done = Done }

local function Press()
	if row == 5 then
		ACTS[WIDE[WideAt(column)][3]]()
	elseif keys[row][column].char then
		Put(Capital() and Upper(keys[row][column].char) or keys[row][column].char)
	end
end

local function Key(r, c, columns)
	local key = UI.Panel(root, "panel", "border", "Button")
	key:SetSize(WIDTH / COLUMNS * columns - 5, STEP - 5)
	key:SetPoint("TOPLEFT", (c - 1) * WIDTH / COLUMNS + 2, -(r - 1) * STEP - 2)
	key.text = UI.Text(key, columns > 1 and 16 or 20, "text")
	key.text:SetPoint("CENTER")
	key.ring = Kit.Ring(key, 3, 2)
	key:SetScript("OnClick", function()
		row, column = r, c
		Press()
	end)
	return key
end

local function Build()
	root = CreateFrame("Frame", nil, ns.window)
	root:SetSize(WIDTH, Keyboard.HEIGHT)
	for r = 1, 4 do
		keys[r] = {}
		for c = 1, COLUMNS do
			keys[r][c] = Key(r, c, 1)
		end
	end
	local c = 1
	for i, info in ipairs(WIDE) do
		wide[i] = Key(5, c, info[2])
		c = c + info[2]
	end
	root:EnableKeyboard(true)
	root:SetScript("OnChar", function(_, char)
		if on and char ~= "|" then
			Put(char)
		end
	end)
	root:SetScript("OnKeyDown", function(_, key)
		if not on then
			return
		elseif key == "BACKSPACE" then
			Delete()
		elseif key == "ENTER" and on.lines then
			Put("\n")
		elseif key == "ENTER" then
			Done()
		elseif key == "ESCAPE" then
			Keyboard:Close()
		end
	end)
end

function Keyboard:IsOpen()
	return on ~= nil
end

-- What it is wanted for: { box, most = characters, names, lines, done(), up() = leaving at the top, page = where to put it,
-- close() }. Returns false when it is turned off or no controller is in use.
function Keyboard:Open(new)
	if not ns.db.keyboard or not ns.Input:UsesPad() then
		return false
	end
	if not root then
		Build()
	end
	on, page, row, column, caps = new, 1, 2, 1, nil
	root:SetParent(new.page)
	root:SetFrameLevel(new.page:GetFrameLevel() + 20)
	root:ClearAllPoints()
	root:SetPoint("BOTTOM", new.page)
	root:Show()
	ns.Input:Push(self)
	ns.Hints:Set({ { "A", "Type" }, { "X", "Delete" }, { "Y", "Space" }, { "LS", "Signs" }, { "RS", "Capital" }, { "MENU", "Done" }, { "B", "Close" } })
	Draw()
	return true
end

function Keyboard:Close()
	if on then
		local close = on.close
		on = nil
		root:Hide()
		ns.Input:Pop(self)
		ns.Hints:Reset()
		if close then
			close()
		end
	end
end

local REPEATS = { UP = true, DOWN = true, LEFT = true, RIGHT = true }

function Keyboard:OnButton(key, isRepeat)
	if isRepeat and not REPEATS[key] then
		return
	elseif key == "UP" then
		if row > 1 then
			row = row - 1
		elseif not isRepeat and on.up then
			local up = on.up
			self:Close()
			up()
			return
		end
	elseif key == "DOWN" then
		row = math.min(5, row + 1)
	elseif key == "LEFT" or key == "RIGHT" then
		local step = key == "LEFT" and -1 or 1
		if row == 5 then -- from one wide key to the next
			column = (WideAt(column) - 1 + step) % #WIDE * 2 + 1
		else
			column = (column - 1 + step) % COLUMNS + 1
		end
	elseif key == "A" then
		Press()
		return
	elseif key == "X" then
		Delete()
		return
	elseif key == "Y" then
		Put(" ")
		return
	elseif key == "RS" then
		Shift()
		return
	elseif key == "LS" then
		Turn()
		return
	elseif key == "MENU" then
		Done()
		return
	elseif key == "B" then
		self:Close()
		return
	end
	Draw()
end

ns:On("WINDOW_HIDDEN", function() Keyboard:Close() end)
