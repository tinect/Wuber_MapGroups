-- Wuber MapGroups: unofficial companion addon for Wuber. License: GPL-3.0-only, see LICENSE.
--
-- Groups Wuber's map pins (written against Wuber 2.9.33), applied from outside through its global table.
-- Works on the pins after Wuber has placed them: nothing in Wuber's files or in its driver data changes.

local W = Wuber
if type(W) ~= "table" or type(W.Mod) ~= "function" or type(W.Map) ~= "table" then return end

local M = W.Map
local Base, PinsMod, MapMod = W.Mod("UI.Map.Base"), W.Mod("UI.Map.Pins"), W.Mod("UI.Map.Map")
for _, need in ipairs({ { Base, "pins" }, { Base, "Canvas" }, { Base, "MapShown" }, { Base, "PinsOn" }, { Base, "Stitched" },
	{ Base, "NewFrame" }, { Base, "ClickOver" }, { Base, "Driver" }, { PinsMod, "CanvasMetrics" }, { PinsMod, "SetLevels" },
	{ PinsMod, "Paint" }, { PinsMod, "Tooltip" }, { PinsMod, "Aura" }, { MapMod, "PinLevel" }, { M, "Refresh" }, { M, "SetShown" }, { M, "BookPlace" } }) do
	if need[1][need[2]] == nil then
		print("|cffa974f5Wuber MapGroups|r: Wuber has changed (" .. need[2] .. " is gone), pins are not grouped.")
		return
	end
end

local RADIUS = 50       -- pins this close on the screen (pixels) become one group: a pin with its ring is 48 wide
local MIN_GROUP = 2     -- drivers needed for a group
local TICK = 0.1        -- how often the map's zoom is looked at while it is open (seconds)
local ROWS = 12         -- rows of the list, more with the mouse wheel
local ROW_H, LIST_W, PAD = 22, 270, 10
local PIN_LEVELS = 6    -- frame levels above its own that one of Wuber's pins uses

local MEDIA, PIN = Base.MEDIA, Base.PIN
local BRIGHT, AMBER, PAUSED, FILL, GOLD = Base.BRIGHT, Base.AMBER, Base.PAUSED, Base.FILL, Base.GOLD
local NewFrame, Num, Safe = Base.NewFrame, W.Num, W.Safe
local floor, max, min = math.floor, math.max, math.min

local L = GetLocale() == "deDE" and {
	hide = "Wuber ausblenden", show = "Wuber einblenden",
	hideTip = "Blendet Wubers Fahrer auf der Karte aus oder ein.",
	drivers = "%d Fahrer", open = "%d offen", from = "ab %s", near = "%s und Umgebung",
	left = "Linksklick: alle anzeigen", right = "Rechtsklick: %s in Wuber öffnen", inWuber = "In Wuber öffnen",
	wheel = "%d-%d von %d (Mausrad)",
	stamp = "Stand: vor %s", oldest = "ältester Eintrag: vor %s", sec = "%d s", min = "%d min",
} or {
	hide = "Hide Wuber", show = "Show Wuber",
	hideTip = "Hides or shows Wuber's drivers on the map.",
	drivers = "%d drivers", open = "%d open", from = "from %s", near = "%s and nearby",
	left = "Left-click: show all", right = "Right-click: open %s in Wuber", inWuber = "Open in Wuber",
	wheel = "%d-%d of %d (mouse wheel)",
	stamp = "Updated %s ago", oldest = "oldest entry: %s ago", sec = "%d s", min = "%d min",
}

local groups, shownGroups = {}, 0 -- the pool of group markers, and how many are in use
local list                        -- the list of one group's drivers
local grouped = setmetatable({}, { __mode = "k" }) -- the pins a group stands for now

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function Font(fs, size, weight)
	local T = W.Theme
	if type(T) == "table" and type(T.SetFont) == "function" and pcall(T.SetFont, fs, size, weight) then return end
	fs:SetFontObject(GameFontNormalSmall)
end

local function Tip(owner, title, lines)
	local T = W.Theme
	if type(T) == "table" and type(T.TipShow) == "function" then T.TipShow(owner, title, lines, "ANCHOR_RIGHT") end
end

local function TipHide(owner)
	local T = W.Theme
	if type(T) == "table" and type(T.TipHide) == "function" then T.TipHide(owner) end
end

-- With the game's Gamepad UI on, Wuber's map frames carry no click script: its own way for clicks then (left button only).
local function OnClick(frame, fn)
	if type(W.GamepadUI) == "function" and W.GamepadUI() then
		Base.ClickOver(frame, function(self) Safe("map groups click", fn, self, "LeftButton") end)
	else
		frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		frame:SetScript("OnClick", function(self, button) Safe("map groups click", fn, self, button) end)
	end
end

local function Place(name) return W.PlaceLabel(name) end

local function Ago(seconds)
	seconds = max(0, floor(seconds))
	return seconds < 60 and L.sec:format(seconds) or L.min:format(floor(seconds / 60))
end

-- How old the newest and the oldest word of these drivers is (d.heard; for one passed on by another driver Wuber has the
-- time of that driver's own word in it).
local function Stamp(drivers)
	local newest, oldest
	for _, d in ipairs(drivers) do
		local at = Num(d.heard)
		if at then newest, oldest = max(newest or at, at), min(oldest or at, at) end
	end
	if not newest then return nil end
	local now = GetTime()
	return L.stamp:format(Ago(now - newest)), now - oldest >= 60 and L.oldest:format(Ago(now - oldest)) or nil
end

local RANK = { open = 1, busy = 2, paused = 3 }
local COLOUR = { open = BRIGHT, busy = AMBER, paused = PAUSED }

local function Before(a, b)
	local ra, rb = RANK[a.state] or 3, RANK[b.state] or 3
	if ra ~= rb then return ra < rb end
	local pa, pb = Num(a.price) or 0, Num(b.price) or 0
	if pa ~= pb then return pa < pb end
	return tostring(a.key) < tostring(b.key)
end

---------------------------------------------------------------------------
-- Frame levels: over the map's art, under the quest icons
---------------------------------------------------------------------------

-- The lowest level a quest icon may have on the map as it is now, and the first level over the map's art.
local function QuestLevel(stitched)
	local map = WorldMapFrame
	local fl = map and map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
	local function level(kind)
		if not (fl and fl.GetValidFrameLevel) then return nil end
		local ok, v = pcall(fl.GetValidFrameLevel, fl, kind)
		v = ok and Num(v) or nil
		return v and v > 1 and v or nil
	end
	if stitched then
		local api = OpenMapAPI
		local ok, top
		if type(api) == "table" and type(api.ArtTopLevel) == "function" then ok, top = pcall(api.ArtTopLevel) end
		top = ok and Num(top) or nil
		-- (OpenMap's own icons take six levels from here, Questie's quest icons start above them)
		local icons = level("PIN_FRAME_LEVEL_OPENMAP_ICONS")
		return icons and icons + 6, top
	end
	local quest
	if type(Questie) == "table" then quest = 2020 end -- (Questie's fixed level: 2016, and 4 more for a quest)
	for _, kind in ipairs({ "PIN_FRAME_LEVEL_ACTIVE_QUEST", "PIN_FRAME_LEVEL_QUEST_OFFER", "PIN_FRAME_LEVEL_BONUS_OBJECTIVE" }) do
		local v = level(kind)
		if v then quest = min(quest or v, v) end
	end
	local art = level("PIN_FRAME_LEVEL_MAP_EXPLORATION")
	return quest, art and art + 1
end

-- The level for Wuber's pins, and whether it is a lowered one. "Wuber only" darkens everything below Wuber's own level: there they stay.
local function PinsLevel(child)
	local stitched = Base.Stitched()
	local usual = MapMod.PinLevel(child, stitched)
	if W.db and W.db.mapOnly then return usual, false end
	local quest, art = QuestLevel(stitched)
	if not quest then return usual, false end
	return min(usual, max(quest - PIN_LEVELS - 1, art or 0)), true
end

---------------------------------------------------------------------------
-- The list of a group's drivers
---------------------------------------------------------------------------

local function CloseList()
	if list then list:Hide() end
end

local function FillStamp()
	list.stamp:SetText((Stamp(list.group.drivers)) or "")
end

local function FillList()
	local g = list.group
	local rows, n = g.drivers, #g.drivers
	list.offset = max(0, min(list.offset, n - ROWS))
	list.title:SetText(g.title .. "  ·  " .. L.drivers:format(n))
	local shown = min(n, ROWS)
	for i = 1, ROWS do
		local row, d = list.rows[i], rows[i + list.offset]
		row:SetShown(d ~= nil)
		row.key = d and d.key or nil
		if d then
			row.dest = W.Str(d.dest)
			local c = COLOUR[d.state] or PAUSED
			row.dot:SetVertexColor(c[1], c[2], c[3], 1)
			local name = W.ShowName(W.Str(d.name) or "?", "driver", "as")
			if g.mixed and row.dest then name = name .. "  |cffaba5c9" .. Place(row.dest) .. "|r" end
			row.name:SetText(name)
			row.price:SetText(W.Money(Num(d.price) or 0))
			row:SetAlpha(d.state == "paused" and 0.6 or 1)
			if row.over then PinsMod.Tooltip(row) end
		end
	end
	local more = n > ROWS
	list.more:SetShown(more)
	if more then list.more:SetText(L.wheel:format(list.offset + 1, list.offset + shown, n)) end
	FillStamp()
	list:SetHeight(PAD + 20 + shown * ROW_H + 16 + 30 + PAD)
end

local function BuildList()
	list = NewFrame("Frame", WorldMapFrame)
	list:Hide()
	list:SetWidth(LIST_W)
	list:SetClampedToScreen(true)
	list:EnableMouse(true)
	list:EnableMouseWheel(true)
	list.offset, list.rows = 0, {}
	local edge = list:CreateTexture(nil, "BACKGROUND", nil, 0)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(BRIGHT[1], BRIGHT[2], BRIGHT[3], 0.8)
	local bg = list:CreateTexture(nil, "BACKGROUND", nil, 1)
	bg:SetAllPoints(list)
	bg:SetColorTexture(FILL[1], FILL[2], FILL[3], 1)
	list.title = list:CreateFontString(nil, "OVERLAY")
	Font(list.title, "sub", "bold")
	list.title:SetPoint("TOPLEFT", PAD, -PAD)
	list.title:SetPoint("TOPRIGHT", -PAD, -PAD)
	list.title:SetJustifyH("LEFT")
	list.title:SetWordWrap(false)
	for i = 1, ROWS do
		local row = NewFrame("Button", list)
		row:SetSize(LIST_W - 2 * PAD + 8, ROW_H)
		row:SetPoint("TOPLEFT", PAD - 4, -(PAD + 20 + (i - 1) * ROW_H))
		row.light = row:CreateTexture(nil, "BACKGROUND")
		row.light:SetAllPoints(row)
		row.light:SetColorTexture(1, 1, 1, 0.1)
		row.light:Hide()
		row.dot = row:CreateTexture(nil, "ARTWORK")
		row.dot:SetTexture(MEDIA .. "circle")
		row.dot:SetSize(8, 8)
		row.dot:SetPoint("LEFT", 5, 0)
		row.price = row:CreateFontString(nil, "OVERLAY")
		Font(row.price, "sub", "bold")
		row.price:SetPoint("RIGHT", -5, 0)
		row.price:SetTextColor(GOLD[1], GOLD[2], GOLD[3], 1)
		row.name = row:CreateFontString(nil, "OVERLAY")
		Font(row.name, "sub", "regular")
		row.name:SetPoint("LEFT", row.dot, "RIGHT", 7, 0)
		row.name:SetPoint("RIGHT", row.price, "LEFT", -8, 0)
		row.name:SetJustifyH("LEFT")
		row.name:SetWordWrap(false)
		row:SetScript("OnEnter", function(self)
			self.over = true
			self.light:Show()
			Safe("map groups tip", PinsMod.Tooltip, self) -- (reads the driver from self.key, as for a pin)
		end)
		row:SetScript("OnLeave", function(self)
			self.over = false
			self.light:Hide()
			TipHide(self)
		end)
		OnClick(row, function(self, button)
			local d = self.key and Base.Driver(self.key)
			if not d then return end
			if button == "RightButton" then
				if self.dest and M.BookPlace(self.dest) then CloseList() end
				return
			end
			if d.state == "paused" or self.key == W.myKey then return end
			W.Sound("click")
			local key = self.key
			CloseList()
			W.UI.Show("confirm", key)
		end)
		list.rows[i] = row
	end
	list.more = list:CreateFontString(nil, "OVERLAY")
	Font(list.more, "caption", "regular")
	list.more:SetPoint("BOTTOMRIGHT", -PAD, PAD + 28)
	list.more:SetTextColor(0.67, 0.65, 0.79, 1)
	list.stamp = list:CreateFontString(nil, "OVERLAY")
	Font(list.stamp, "caption", "regular")
	list.stamp:SetPoint("BOTTOMLEFT", PAD, PAD + 28)
	list.stamp:SetTextColor(0.67, 0.65, 0.79, 1)
	local go = NewFrame("Button", list)
	go:SetHeight(24)
	go:SetPoint("BOTTOMLEFT", PAD, PAD)
	go:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	local gbg = go:CreateTexture(nil, "BACKGROUND")
	gbg:SetAllPoints(go)
	gbg:SetColorTexture(BRIGHT[1], BRIGHT[2], BRIGHT[3], 0.35)
	go.text = go:CreateFontString(nil, "OVERLAY")
	Font(go.text, "sub", "bold")
	go.text:SetPoint("CENTER")
	go.text:SetText(L.inWuber)
	OnClick(go, function()
		local place = list.group and list.group.place
		if place and M.BookPlace(place) then CloseList() end
	end)
	list:SetScript("OnMouseWheel", function(self, delta)
		self.offset = self.offset - delta * 3
		Safe("map groups list", FillList)
	end)
	-- a click anywhere else closes it (the group's own click does that itself)
	list:SetScript("OnEvent", function(self)
		if not self:IsMouseOver() and not (self.group and self.group:IsMouseOver()) then self:Hide() end
	end)
	list:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
	list:SetScript("OnHide", function(self) -- (also when the map closes: it does not come back with it)
		self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
		self.group = nil
		self:Hide()
	end)
end

local function AttachList(g)
	list.group = g
	list.keys = {}
	for _, d in ipairs(g.drivers) do list.keys[d.key] = true end
	list:ClearAllPoints()
	list:SetPoint("LEFT", g, "RIGHT", 8, 0)
	FillList()
end

local function ToggleList(g)
	if list and list:IsShown() and list.group == g then CloseList() return end
	if not list then BuildList() end
	list.offset = 0
	list:SetFrameLevel(min(9500, WorldMapFrame.ScrollContainer:GetFrameLevel() + 7000))
	AttachList(g)
	list:Show()
end

-- After the pins were grouped anew: the open list stays with the group its drivers are in now.
local function KeepList()
	if not (list and list:IsShown()) then return end
	local found, most = nil, 0
	for i = 1, shownGroups do
		local same = 0
		for _, d in ipairs(groups[i].drivers) do
			if list.keys[d.key] then same = same + 1 end
		end
		if same > most then found, most = groups[i], same end
	end
	if found then AttachList(found) else CloseList() end
end

---------------------------------------------------------------------------
-- Group markers
---------------------------------------------------------------------------

local function GroupTip(g)
	local lines = { { L.drivers:format(#g.drivers) .. "  ·  " .. L.open:format(g.open), "white" } }
	if g.cheapest then lines[#lines + 1] = { L.from:format(W.Money(g.cheapest)), "gold" } end
	local newest, oldest = Stamp(g.drivers)
	lines[#lines + 1] = newest and { newest, "muted" } or nil
	lines[#lines + 1] = oldest and { oldest, "muted" } or nil
	lines[#lines + 1] = { L.left, "glow" }
	if g.place then lines[#lines + 1] = { L.right:format(Place(g.place)), "glow" } end
	Tip(g, g.title, lines)
end

-- Wuber's own tag by the cursor ("Ride here · Gadgetzan ...") says nearly the same as a group's tooltip: not seen while the
-- mouse is on a group. Wuber shows and hides that frame itself, so only its alpha is changed. It is made at the first use.
local rideTag, overGroup

local function UpdateRideTag()
	local over = overGroup ~= nil and overGroup:IsVisible()
	if not rideTag then
		local child = over and Base.Canvas()
		if not child then return end
		for _, f in ipairs({ child:GetChildren() }) do
			if f.host == child and f.wuberShown ~= nil and f.text then rideTag = f break end
		end
		if not rideTag then return end
	end
	local alpha = over and 0 or 1
	if rideTag.wuberGroupsAlpha ~= alpha then
		rideTag.wuberGroupsAlpha = alpha
		rideTag:SetAlpha(alpha)
	end
end

local function NewGroup(parent)
	local g = NewFrame("Button", parent)
	g:Hide()
	g:SetSize(PIN, PIN)
	-- the look of Wuber's own pin (glow, ring, disc), with the number where the portal is
	local glow = g:CreateTexture(nil, "BACKGROUND")
	glow:SetTexture(MEDIA .. "glow")
	glow:SetSize(PIN * 2.4, PIN * 2.4)
	glow:SetPoint("CENTER")
	glow:SetVertexColor(BRIGHT[1], BRIGHT[2], BRIGHT[3], 0.6)
	g.glow = glow
	g.ring = PinsMod.Aura(g, PIN)
	g.ring:Hide()
	local body = NewFrame("Frame", g)
	body:SetAllPoints(g)
	g.body = body
	local function circle(size, layer, sub, file)
		local t = body:CreateTexture(nil, layer, nil, sub)
		t:SetTexture(MEDIA .. file)
		t:SetSize(size, size)
		t:SetPoint("CENTER")
		return t
	end
	circle(PIN * 1.7, "BACKGROUND", 0, "shadow"):SetVertexColor(0, 0, 0, 0.6)
	g.edge = circle(PIN, "ARTWORK", 0, "circle")
	circle(PIN - 4, "ARTWORK", 1, "circle"):SetVertexColor(FILL[1], FILL[2], FILL[3], 1)
	g.light = circle(PIN - 4, "ARTWORK", 2, "circle")
	g.light:SetVertexColor(1, 1, 1, 0.15)
	g.light:Hide()
	g.count = body:CreateFontString(nil, "OVERLAY")
	Font(g.count, "sub", "bold")
	g.count:SetPoint("CENTER")
	g.count:SetTextColor(1, 1, 1, 1)
	g.tag = body:CreateTexture(nil, "ARTWORK", nil, 0)
	g.tag:SetColorTexture(FILL[1], FILL[2], FILL[3], 0.9)
	g.price = body:CreateFontString(nil, "OVERLAY")
	Font(g.price, "caption", "bold")
	g.price:SetPoint("TOP", g, "BOTTOM", 0, -14) -- (the ring reaches 12 below the disc)
	g.price:SetTextColor(GOLD[1], GOLD[2], GOLD[3], 1)
	g.tag:SetPoint("TOPLEFT", g.price, "TOPLEFT", -4, 1)
	g.tag:SetPoint("BOTTOMRIGHT", g.price, "BOTTOMRIGHT", 4, -1)
	g:SetScript("OnEnter", function(self)
		self.over = true
		self.light:Show()
		overGroup = self
		Safe("map groups tag", UpdateRideTag)
		Safe("map groups tip", GroupTip, self)
	end)
	g:SetScript("OnLeave", function(self)
		self.over = false
		self.light:Hide()
		if overGroup == self then overGroup = nil end
		Safe("map groups tag", UpdateRideTag)
		TipHide(self)
	end)
	OnClick(g, function(self, button)
		TipHide(self)
		if button == "RightButton" then
			if self.place then M.BookPlace(self.place) end
			CloseList()
		else
			W.Sound("click")
			ToggleList(self)
		end
	end)
	return g
end

-- What a group shows: its drivers in order, the place most of them go to, the cheapest open price.
local function Describe(g, members)
	local drivers, count, places = {}, {}, 0
	g.open, g.cheapest, g.place = 0, nil, nil
	for i, m in ipairs(members) do
		local d = m.driver
		drivers[i] = d
		if d.state == "open" then
			g.open = g.open + 1
			local p = Num(d.price)
			if p and (not g.cheapest or p < g.cheapest) then g.cheapest = p end
		end
		local dest = W.Str(d.dest)
		if dest then
			if not count[dest] then count[dest], places = 0, places + 1 end
			count[dest] = count[dest] + 1
		end
	end
	for dest, n in pairs(count) do
		if not g.place or n > count[g.place] or (n == count[g.place] and dest < g.place) then g.place = dest end
	end
	table.sort(drivers, Before)
	g.drivers, g.mixed = drivers, places > 1
	local name = g.place and Place(g.place) or "Wuber"
	g.title = g.mixed and L.near:format(name) or name
	g.count:SetText(#drivers)
	local c = g.open > 0 and BRIGHT or COLOUR[drivers[1].state] or PAUSED
	g.edge:SetVertexColor(c[1], c[2], c[3], 1)
	g.price:SetText(g.cheapest and L.from:format(W.Money(g.cheapest)) or "")
	g.tag:SetShown(g.cheapest ~= nil)
	g.glow:SetShown(g.open > 0)
	if g.over then GroupTip(g) end
end

---------------------------------------------------------------------------
-- Grouping
---------------------------------------------------------------------------

local lastW, lastH, lastS

local function HideGroups(from)
	for i = from, shownGroups do groups[i]:Hide() end
	shownGroups = min(shownGroups, from - 1)
end

-- A pin a group stood for is a pin again: Paint starts what hiding it had stopped.
local function Ungroup(pin)
	grouped[pin] = nil
	local d = pin.key and Base.Driver(pin.key)
	if d then
		pin:Show()
		PinsMod.Paint(pin, d, pin.chosen, pin.glow, pin.creator)
	end
end

local function HookPin(pin)
	if pin.wuberGroupsHooked then return end
	pin.wuberGroupsHooked = true
	local click = pin:GetScript("OnClick")
	if not click then return end -- (Gamepad UI: no click script to add to)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	pin:SetScript("OnClick", function(self, button, ...)
		if button ~= "RightButton" then return click(self, button, ...) end
		local d = self.key and Base.Driver(self.key)
		if d and W.Str(d.dest) then Safe("map groups click", M.BookPlace, d.dest) end
	end)
end

local function Near(a, b)
	local dx, dy = a.x - b.x, a.y - b.y
	return dx * dx + dy * dy <= RADIUS * RADIUS
end

local function Regroup()
	local child = Base.Canvas()
	local w, h, s
	if child and Base.MapShown() and Base.PinsOn() then w, h, s = PinsMod.CanvasMetrics(child) end
	if not w then
		HideGroups(1)
		CloseList()
		return
	end
	lastW, lastH, lastS = w, h, s

	-- every pin that shows a driver, where it is on the screen. The chosen driver and your own pin stay by themselves
	local spots, alone = {}, {}
	for _, pin in ipairs(Base.pins) do
		if pin.key and pin.nx then
			HookPin(pin)
			local d = not pin.own and not pin.chosen and Base.Driver(pin.key)
			if d then
				spots[#spots + 1] = { pin = pin, driver = d, key = tostring(pin.key), near = 0,
					x = pin.nx * w * s + (pin.dx or 0) * PIN, y = pin.ny * h * s + (pin.dy or 0) * PIN }
			else
				alone[#alone + 1] = pin
			end
		else
			grouped[pin] = nil
		end
	end
	-- the pin with the most neighbours first; by name among equals, so that a new price moves no group
	for i = 1, #spots do
		for j = i + 1, #spots do
			if Near(spots[i], spots[j]) then
				spots[i].near, spots[j].near = spots[i].near + 1, spots[j].near + 1
			end
		end
	end
	table.sort(spots, function(a, b)
		if a.near ~= b.near then return a.near > b.near end
		return a.key < b.key
	end)

	local level, lowered = PinsLevel(child)
	local n = 0
	for i, spot in ipairs(spots) do
		if not spot.done then
			spot.done = true
			local members, x, y = { spot }, spot.x, spot.y
			if spot.near > 0 then
				for j = i + 1, #spots do
					local other = spots[j]
					if not other.done and Near(spot, other) then
						members[#members + 1] = other
						x, y = x + other.x, y + other.y
					end
				end
			end
			if #members >= MIN_GROUP then
				n = n + 1
				local g = groups[n]
				if not g then
					g = NewGroup(child)
					groups[n] = g
				end
				for _, m in ipairs(members) do
					m.done = true
					grouped[m.pin] = true
					m.pin:Hide()
				end
				Describe(g, members)
				-- one size at every zoom, as Wuber's pins (offsets are in the marker's own scaled units)
				g:SetScale(1 / s)
				g:ClearAllPoints()
				g:SetPoint("CENTER", child, "TOPLEFT", x / #members, -y / #members)
				local want = level + PIN_LEVELS - 2 -- (disc, ring, body: the last one level with the top of a pin)
				if g.level ~= want then
					g.level = want
					g:SetFrameLevel(want)
					g.ring.frame:SetFrameLevel(want + 1)
					g.body:SetFrameLevel(want + 2)
				end
				g:Show()
				if g.open > 0 then g.ring:Start() else g.ring:Hide() end
			else
				alone[#alone + 1] = spot.pin
			end
		end
	end
	for _, pin in ipairs(alone) do
		if grouped[pin] then Ungroup(pin) end
		if lowered then PinsMod.SetLevels(pin, level) end
	end
	HideGroups(n + 1)
	shownGroups = n
	KeepList()
end

---------------------------------------------------------------------------
-- "Hide Wuber" on the map
---------------------------------------------------------------------------

local toggle

local function PaintToggle()
	if not toggle then return end
	local on = Base.PinsOn()
	toggle.text:SetText(on and L.hide or L.show)
	toggle:SetWidth(max(60, (Num(toggle.text:GetStringWidth()) or 0) + 28))
	-- above Wuber's own "Wuber only" button, in the corner that one is in
	local only = type(M.OnlyPill) == "function" and M.OnlyPill()
	local corner = only and only.left and "BOTTOMLEFT" or "BOTTOMRIGHT"
	if toggle.corner ~= corner then
		toggle.corner = corner
		toggle:ClearAllPoints()
		toggle:SetPoint(corner, WorldMapFrame.ScrollContainer, corner, corner == "BOTTOMLEFT" and 12 or -12, 44)
	end
end

local function EnsureToggle()
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if toggle or not sc then return end
	toggle = NewFrame("Button", sc)
	toggle:SetSize(110, 26)
	toggle:SetFrameLevel(min(9990, sc:GetFrameLevel() + 600))
	for i, tc in ipairs({ { 0, 0.25 }, { 0.75, 1 }, { 0.25, 0.75 } }) do
		local t = toggle:CreateTexture(nil, "BACKGROUND")
		t:SetTexture(MEDIA .. "pill")
		t:SetTexCoord(tc[1], tc[2], 0, 1)
		t:SetVertexColor(FILL[1], FILL[2], FILL[3], 0.94)
		if i == 3 then
			t:SetPoint("TOPLEFT", 13, 0)
			t:SetPoint("BOTTOMRIGHT", -13, 0)
		else
			t:SetSize(13, 26)
			t:SetPoint(i == 1 and "LEFT" or "RIGHT")
		end
	end
	toggle.text = toggle:CreateFontString(nil, "OVERLAY")
	Font(toggle.text, "sub", "medium")
	toggle.text:SetPoint("CENTER")
	toggle.text:SetTextColor(0.67, 0.65, 0.79, 1)
	OnClick(toggle, function()
		W.Sound("click")
		M.SetShown(not Base.PinsOn()) -- (Wuber's own setting "Drivers on the world map")
	end)
	toggle:SetScript("OnEnter", function(self) Tip(self, Base.PinsOn() and L.hide or L.show, { L.hideTip }) end)
	toggle:SetScript("OnLeave", TipHide)
end

---------------------------------------------------------------------------
-- Asking for drivers while the map is open
---------------------------------------------------------------------------

-- Wuber asks for its drivers only while its own window is open (Net.RingRider: one driver about every 45 s for all they
-- know), so on an open map they ran out after 2.5 minutes. For that one clock of Wuber's, and for the questions it puts in
-- the outbox, the open map counts as the open window. Everything else asks UI.IsShown as before and gets the plain answer.
-- Wuber's own limits hold: its pace, no questions during a ride or while you drive yourself.
local LOOK_AFTER = 1    -- seconds the map must be open: a glance at it asks nobody
local LOOK_AGAIN = 45   -- a map closed and opened again starts a new round at most this often

local Rider, Budget, UI = W.Mod("Net.RingRider"), W.Mod("Net.RingBudget"), W.UI
if type(Rider.tick) == "function" and type(Budget.offer) == "function" and type(UI) == "table" and type(UI.IsShown) == "function" then
	local isShown, tick, offer = UI.IsShown, Rider.tick, Budget.offer
	local asUI, since, looking, startedAt = false, nil, false, nil

	function UI.IsShown()
		if asUI then return true end
		return isShown()
	end

	local function onMap() return Base.MapShown() and Base.PinsOn() end

	local function with(fn, ...)
		asUI = true
		local out = { pcall(fn, ...) }
		asUI = false
		if not out[1] then error(out[2], 0) end
		return unpack(out, 2)
	end

	-- (once a second, by Wuber's clock)
	function Rider.tick()
		if isShown() or not onMap() then
			since, looking = nil, false
			return tick()
		end
		local t = GetTime()
		since = since or t
		if not looking and t - since >= LOOK_AFTER and not (startedAt and t - startedAt < LOOK_AGAIN) then
			looking, startedAt = true, t
		end
		if looking then return with(tick) end
		return tick()
	end

	-- a question's words are made when it leaves, a moment later: Wuber asks again then whether anybody is looking
	function Budget.offer(class, key, addr, kind, args, ...)
		if asUI and type(args) == "function" then
			local plain = args
			args = function()
				if onMap() then return with(plain) end
				return plain()
			end
		end
		return offer(class, key, addr, kind, args, ...)
	end
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------

local ticker

-- Zooming changes which pins are close to each other; Wuber only moves its pins then.
local function Tick(self, elapsed)
	self.wait = (self.wait or 0) + elapsed
	if self.wait < TICK then return end
	self.wait = 0
	if overGroup or rideTag then Safe("map groups tag", UpdateRideTag) end
	-- the ages in the open tooltip and list, once a second
	self.age = (self.age or 0) + 1
	if self.age * TICK >= 1 then
		self.age = 0
		if overGroup and overGroup:IsVisible() then Safe("map groups tip", GroupTip, overGroup) end
		if list and list:IsShown() and list.group then Safe("map groups list", FillStamp) end
	end
	if not Base.PinsOn() then return end
	local child = Base.Canvas()
	if not child then return end
	local w, h, s = PinsMod.CanvasMetrics(child)
	if w and (w ~= lastW or h ~= lastH or s ~= lastS) then Safe("map groups", Regroup) end
end

local refresh = M.Refresh
function M.Refresh(...)
	refresh(...)
	if not Base.MapShown() then return end
	if not ticker then
		ticker = NewFrame("Frame", WorldMapFrame)
		ticker:SetScript("OnUpdate", Tick)
	end
	Safe("map groups", Regroup)
	Safe("map groups button", function()
		EnsureToggle()
		PaintToggle()
	end)
end
