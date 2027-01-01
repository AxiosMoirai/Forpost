-- One question with a box to type the answer in. It takes the place of what a tab shows in one of its rows.
local ADDON, ns = ...

local UI, Kit = ns.UI, ns.Kit

local Question = {}
ns.Question = Question

local asking -- { tab, row, label, hint, most, names, text, what() = words below the box, save(text) = true when it is done, other = { name, act() } on Y }
local page

local function Stop()
	asking = nil
	ns.window:Refresh()
end

local function Save()
	if asking and asking.save(strtrim(asking.text)) then
		Stop()
	end
end

local function Build()
	page = CreateFrame("Frame", nil, ns.window)
	page:SetSize(536, 436)
	page.leave = "Back"
	page.label = UI.Text(page, 15, "accent")
	page.label:SetPoint("TOPLEFT", 4, -2)
	page.box = Kit.TextBox(page, 40, 120, false, Save, function(text)
		if asking then
			asking.text = text
		end
	end)
	page.box:SetPoint("TOPLEFT", 0, -24)
	page.box:SetPoint("TOPRIGHT", 0, -24)
	page.what = UI.Text(page, 15, "dim")
	page.what:SetPoint("TOPLEFT", 4, -80)
	page.what:SetWidth(528)
	page.what:SetMaxLines(6)
	page.what:SetJustifyH("LEFT")

	function page:Refresh()
		if asking then
			self.label:SetText(asking.label)
			self.box.hint:SetText(asking.hint)
			self.box.edit:SetMaxLetters(asking.most)
			self.box:Set(asking.text)
			self.what:SetText(asking.what())
		end
	end

	function page:Focus(on)
		self:Refresh()
		self.box.ring:SetShown(on or false)
		if not on then
			self.box.edit:ClearFocus()
		end
	end

	function page:Write()
		if not ns.Keyboard:Open({ box = self.box, most = asking.most, names = asking.names, page = self, done = Save }) then
			self.box.edit:SetFocus()
		end
	end

	function page:OnButton(key, isRepeat)
		if self.box.edit:HasFocus() and (key == "A" or key == "B") then
			self.box.edit:ClearFocus()
		elseif isRepeat then
			return true
		elseif key == "A" then
			self:Write()
		elseif key == "X" then
			Save()
		elseif key == "Y" and asking and asking.other then
			local act = asking.other[2]
			Stop()
			act()
		elseif key == "B" then
			Stop()
		else
			return key == "UP" or key == "DOWN" or key == "RIGHT" or key == "Y"
		end
		return true
	end

	function page:Hints()
		if self.box.edit:HasFocus() then
			return { { "A", "Done" } }
		end
		return { { "A", "Type" }, { "X", "Save" }, asking and asking.other and { "Y", asking.other[1] } or nil }
	end
end

function Question:Ask(new)
	if not page then
		Build()
	end
	asking = new
	ns.window:Refresh()
	page:Write()
end

-- For a tab's Fill: the page while it is asked in this row. Another row or tab ends it.
function Question:Page(tab, row)
	if asking and asking.tab == tab and asking.row == row then
		return page
	end
	asking = nil
end

function Question:Close()
	asking = nil
	if page then
		page:Focus(false)
	end
end

ns:On("WINDOW_HIDDEN", function() Question:Close() end)
