-- Wuber MapGroups: unofficial companion addon for Wuber. License: GPL-3.0-only, see LICENSE.
--
-- Groups Wuber's map pins (written against Wuber 3.0.0), applied from outside through its global table.
-- Works on the pins after Wuber has placed them: nothing in Wuber's files or in its driver data changes.

local _, ns = ...
local opt = ns.opt
local W = Wuber
if type(W) ~= "table" or type(W.Mod) ~= "function" or type(W.Map) ~= "table" then return end

local NEEDS = 3 -- the first number of the oldest Wuber version this addon works with (3.0.0)
local major = tonumber(tostring(W.VERSION):match("^(%d+)"))
if major and major < NEEDS then
	print("|cffa974f5Wuber MapGroups|r: " .. (GetLocale() == "deDE" and "braucht Wuber %d.0.0 oder neuer, installiert ist %s. Bitte Wuber aktualisieren."
		or "needs Wuber %d.0.0 or newer, you have %s. Please update Wuber."):format(NEEDS, tostring(W.VERSION)))
	return
end

local M, T, UI = W.Map, W.Theme, W.UI
local Base, PinsMod, MapMod = W.Mod("UI.Map.Base"), W.Mod("UI.Map.Pins"), W.Mod("UI.Map.Map")
for _, need in ipairs({ { Base, "pins" }, { Base, "Canvas" }, { Base, "MapShown" }, { Base, "MapFit" }, { Base, "OnMap" }, { Base, "Pic" },
	{ Base, "PinsOn" }, { Base, "Stitched" }, { Base, "NewFrame" }, { Base, "ClickOver" }, { Base, "Driver" }, { PinsMod, "CanvasMetrics" },
	{ PinsMod, "SetLevels" }, { PinsMod, "Draw" }, { PinsMod, "StopPulse" }, { PinsMod, "StopCreator" }, { PinsMod, "Tooltip" },
	{ PinsMod, "Ring" }, { PinsMod, "PriceTag" }, { PinsMod, "Under" }, { PinsMod, "Acts" }, { MapMod, "PinLevel" }, { M, "Refresh" },
	{ M, "SetShown" }, { M, "BookPlace" }, { T, "Text" }, { T, "Pill" }, { T, "Surface" }, { T, "OnTheme" }, { UI, "Act" } }) do
	if need[1][need[2]] == nil then
		print("|cffa974f5Wuber MapGroups|r: Wuber has changed (" .. need[2] .. " is gone), pins are not grouped.")
		return
	end
end

local TICK = 0.1        -- how often the map's zoom is looked at while it is open (seconds)
local ROW_H, LIST_W, PAD = 22, 270, 10
local SMALLEST = 0.85   -- Wuber draws its pins smaller on a small map (down to 2/3); a group no smaller than this, for its number
local UNREAD = 0.5      -- seconds a row of the list takes no click after it turned into another driver under the mouse
local PIN_LEVELS = 7    -- frame levels above its own that one of Wuber's pins uses

local MEDIA, PIN = Base.MEDIA, Base.PIN
local NewFrame, OnMap, Pic, Num, Safe = Base.NewFrame, Base.OnMap, Base.Pic, W.Num, W.Safe
local abs, floor, max, min = math.abs, math.floor, math.max, math.min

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

local function Tip(owner, title, lines) T.TipShow(owner, title, lines, "ANCHOR_RIGHT") end
local function TipHide(owner) T.TipHide(owner) end

-- With the game's Gamepad UI on, Wuber's map frames carry no click script: its own way for clicks then (left button only).
local function OnClick(frame, fn)
	if type(W.GamepadUI) == "function" and W.GamepadUI() then
		frame:SetScript("OnMouseDown", nil)
		frame:SetScript("OnMouseUp", nil)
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
local COLOUR = { open = "accent", busy = "amber", paused = "off" } -- (by Wuber's names: every theme has its own)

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

-- The level of the pins with "Wuber only" on: over the highest one the game's map has for its icons, but under the dungeon maps that Leatrix
-- Maps lays over the map (100 above that one) and OpenMap's (at about 8800).
local function Top()
	local map = WorldMapFrame
	local fl = map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
	local ok, v
	if fl and fl.GetValidFrameLevel then ok, v = pcall(fl.GetValidFrameLevel, fl, "PIN_FRAME_LEVEL_TOPMOST", 1000) end
	v = ok and Num(v) or nil
	return v and v > 1 and min(v + 10, 8000) or 8000
end

-- With "Wuber only" the pins leave the map's canvas for a layer beside it: OpenMap keeps its own icons (flight points, dungeons, boats) on
-- one too, and it is drawn whole, so no level on the canvas is sure to be over it. The layer has the canvas's scale at every moment, so
-- a pin's size and place, which stay reckoned from the canvas, are the same on both.
local layer
local function Layer(child)
	local sc = WorldMapFrame.ScrollContainer
	if not layer then
		layer = NewFrame("Frame", sc)
		layer:SetAllPoints(sc)
		layer:SetClipsChildren(true)
		local function follow()
			local s = Num(child:GetScale())
			if s and s > 0 then layer:SetScale(s) end
			layer:SetAlpha(Num(child:GetAlpha()) or 1) -- (OpenMap makes the canvas see-through while it shows a view of its own)
		end
		hooksecurefunc(child, "SetScale", follow)
		hooksecurefunc(child, "SetAlpha", follow)
		follow()
	end
	local level = Top()
	if layer:GetFrameLevel() ~= level then layer:SetFrameLevel(level) end
	return layer
end

-- Puts a frame of the canvas on the layer, or back. True: it was moved, and has lost its level.
local onLayer = setmetatable({}, { __mode = "k" })
local function PutOn(f, child, up)
	if (onLayer[f] or false) == up then return false end
	onLayer[f] = up or nil
	f:SetParent(up and Layer(child) or child)
	return true
end

local function WuberOnly() return W.db ~= nil and W.db.mapOnly == true and Base.PinsOn() end

-- The level for Wuber's pins, and whether it is another one than Wuber's own: under the quest icons, or with "Wuber only" over everything
-- (Wuber's own level is over the map's art, but OpenMap and Questie have icons above that).
local function PinsLevel(child)
	local stitched = Base.Stitched()
	local usual = MapMod.PinLevel(child, stitched)
	if WuberOnly() then return Top() + 1, true end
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

local FillList

local function Row(i)
	local row = list.rows[i]
	if row then return row end
	row = NewFrame("Button", list)
	-- (Wuber 3.0.2: the card of a pin also names the drivers on the screen under it, but never on the chosen driver's pin. Nor on a row:
	-- it is about its own driver, whatever pins the list lies over)
	row.chosen = true
	row:SetSize(LIST_W - 2 * PAD + 8, ROW_H)
	row:SetPoint("TOPLEFT", PAD - 4, -(PAD + 20 + (i - 1) * ROW_H))
	row.light = row:CreateTexture(nil, "BACKGROUND")
	row.light:SetAllPoints(row)
	row.light:SetColorTexture(0.5, 0.5, 0.5, 0.25)
	row.light:Hide()
	row.dot = row:CreateTexture(nil, "ARTWORK")
	row.dot:SetTexture(MEDIA .. "circle")
	row.dot:SetSize(8, 8)
	row.dot:SetPoint("LEFT", 5, 0)
	row.price = T.Text(row, "sub", "fare", "RIGHT", "bold")
	row.price:SetPoint("RIGHT", -5, 0)
	row.name = T.Text(row, "sub", "white", "LEFT", "regular")
	row.name:SetPoint("LEFT", row.dot, "RIGHT", 7, 0)
	row.name:SetPoint("RIGHT", row.price, "LEFT", -8, 0)
	row:SetScript("OnEnter", function(self)
		self.over, self.till = true, nil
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
		-- (as on a pin: nothing opens while the row is unread, or when the driver is dearer or goes elsewhere by now)
		if self.till and GetTime() < self.till then return end
		if UI.Act(PinsMod, "open", { key = self.key, price = self.fare, place = self.dest }) then
			CloseList()
		else
			FillList()
		end
	end)
	list.rows[i] = row
	return row
end

function FillList()
	local g = list.group
	local rows, n = g.drivers, #g.drivers
	list.offset = max(0, min(list.offset, n - opt.rows))
	list.title:SetText(g.title .. "  ·  " .. L.drivers:format(n))
	local shown = min(n, opt.rows)
	for i = 1, max(shown, #list.rows) do
		local row, d = Row(i), i <= shown and rows[i + list.offset] or nil
		row:SetShown(d ~= nil)
		if row.over and d and (row.key ~= d.key or (Num(d.price) or 0) > (row.fare or 0) or row.dest ~= W.Str(d.dest)) then
			row.till = GetTime() + UNREAD
		end
		row.key, row.fare = d and d.key or nil, d and Num(d.price) or 0
		if d then
			row.dest = W.Str(d.dest)
			row.dot:SetVertexColor(OnMap(COLOUR[d.state] or "off"))
			local name = W.ShowName(W.Str(d.name) or "?", "driver", "as")
			if g.mixed and row.dest then name = name .. "  |cffaba5c9" .. Place(row.dest) .. "|r" end
			row.name:SetText(name)
			row.price:SetText(W.Money(Num(d.price) or 0))
			row:SetAlpha(d.state == "paused" and 0.6 or 1)
			if row.over then PinsMod.Tooltip(row) end
		end
	end
	local more = n > opt.rows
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
	T.Surface(list, "float")
	list.title = T.Text(list, "sub", "white", "LEFT", "bold")
	list.title:SetPoint("TOPLEFT", PAD, -PAD)
	list.title:SetPoint("TOPRIGHT", -PAD, -PAD)
	list.more = T.Text(list, "caption", "quiet", "RIGHT", "regular")
	list.more:SetPoint("BOTTOMRIGHT", -PAD, PAD + 28)
	list.stamp = T.Text(list, "caption", "quiet", "LEFT", "regular")
	list.stamp:SetPoint("BOTTOMLEFT", PAD, PAD + 28)
	local go = T.Pill(nil, L.inWuber, "violet", LIST_W - 2 * PAD, 24)
	go:SetParent(list)
	go:SetPoint("BOTTOM", 0, PAD)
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
	T.OnTheme(list, function(self) if self.group then FillList() end end)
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
	list:SetFrameLevel(min(9500, max(Top() + 200, WorldMapFrame.ScrollContainer:GetFrameLevel() + 7000)))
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
	if list and list:IsShown() and list.group == g then return end -- (its list is open and says it all)
	local lines = { { L.drivers:format(#g.drivers) .. "  ·  " .. L.open:format(g.open), "white" } }
	if g.cheapest then lines[#lines + 1] = { L.from:format(W.Money(g.cheapest)), "gold" } end
	local newest, oldest = Stamp(g.drivers)
	lines[#lines + 1] = newest and { newest, "muted" } or nil
	lines[#lines + 1] = oldest and { oldest, "muted" } or nil
	lines[#lines + 1] = { L.left, "glow" }
	if g.place then lines[#lines + 1] = { L.right:format(Place(g.place)), "glow" } end
	Tip(g, g.title, lines)
end

local overGroup -- the group the mouse is on

-- The mouse has come to a group, or left it. Wuber is told as for a pin of its own (Under): its card by the cursor, which says nearly the
-- same about the place, stays away then.
local function Hover(g, on)
	if (g.over or false) == on then return end
	g.over = on
	g.light:SetShown(on)
	PinsMod.Under(g, on)
	if on then
		overGroup = g
		GroupTip(g)
	else
		if overGroup == g then overGroup = nil end
		if type(MapMod.hover) == "table" then MapMod.hover.left = GetTime() end
		TipHide(g)
	end
end

local function PaintGroup(g)
	g.edge:SetVertexColor(OnMap(g.open > 0 and "accent" or COLOUR[g.drivers[1].state] or "off"))
	local red, green, blue = OnMap("accent")
	g.glow:SetVertexColor(red, green, blue, 0.6)
end

local function NewGroup(parent)
	local g = NewFrame("Button", parent)
	g:Hide()
	g:SetSize(PIN, PIN)
	-- the look of Wuber's own pin (glow, ring with its light, dark disc in a coloured rim), with the number where the portal is
	g.glow = Pic(g, "glow", "glow", PIN * 3, "BACKGROUND", 0)
	g.ring = PinsMod.Ring(g, PIN)
	g.ring:Hide()
	local body = NewFrame("Frame", g)
	body:SetAllPoints(g)
	g.body = body
	Pic(body, "discglow", "shadow", PIN * 1.75, "BACKGROUND", 0):SetVertexColor(0, 0, 0, 0.6)
	Pic(body, nil, "circle", PIN + 2, "BORDER", 1):SetVertexColor(0, 0, 0, 0.85)
	g.edge = Pic(body, nil, "circle", PIN, "ARTWORK", 0)
	Pic(body, nil, "circle", PIN - 3, "ARTWORK", 1):SetVertexColor(0, 0, 0, 1)
	g.light = Pic(body, nil, "circle", PIN - 3, "ARTWORK", 2)
	g.light:SetVertexColor(1, 1, 1, 0.2)
	g.light:Hide()
	g.count = T.Text(body, "sub", "white", "CENTER", "bold")
	g.count:SetPoint("CENTER")
	g.count:SetTextColor(1, 1, 1, 1) -- (on the black disc, in a light theme too)
	g.tag = PinsMod.PriceTag(body)
	g.tag:SetPoint("TOP", body, "BOTTOM", 0, -15) -- (the ring reaches 12 below the disc)
	g:SetScript("OnEnter", function(self) Safe("map groups tip", Hover, self, true) end)
	g:SetScript("OnLeave", function(self) Safe("map groups tip", Hover, self, false) end)
	g:HookScript("OnHide", function(self) Safe("map groups tip", Hover, self, false) end)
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
	T.OnTheme(g, function(self) if self.drivers then PaintGroup(self) end end)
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
	PaintGroup(g)
	if g.cheapest then g.tag:Say(L.from:format(W.Money(g.cheapest))) end
	g.tag:SetShown(g.cheapest ~= nil)
	g.glow:SetShown(g.open > 0)
	if g.over then GroupTip(g) end
end

---------------------------------------------------------------------------
-- Grouping
---------------------------------------------------------------------------

local lastW, lastH, lastS, lastFit, lastWide

local function HideGroups(from)
	for i = from, shownGroups do groups[i]:Hide() end
	shownGroups = min(shownGroups, from - 1)
end

-- A pin a group stood for is a pin again: what hiding it had stopped starts anew.
local function Ungroup(pin)
	grouped[pin] = nil
	if pin.key == nil or type(pin.data) ~= "table" then return end
	PinsMod.StopPulse(pin)
	PinsMod.StopCreator(pin)
	PinsMod.Draw(pin, pin.data)
	pin:Show()
end

-- The price under an open driver who is in no group, as under a group. (The chosen driver has Wuber's own; your own pin gets none.)
local prices = setmetatable({}, { __mode = "k" })
local function PriceUnder(pin)
	local v, tag = pin.data, prices[pin]
	local show = opt.prices and type(v) == "table" and v.state == "open" and not v.own and not v.price and (Num(v.fare) or 0) > 0
	if not show then
		if tag then tag:Hide() end
		return
	end
	if not tag then
		tag = PinsMod.PriceTag(pin)
		prices[pin] = tag
	end
	tag:Say(W.Money(v.fare))
	-- (as Wuber places its own: not smaller on a small map, and 15 below the disc, clear of the ring)
	local scale = max(1, 1 / (Num(pin.on) or 1))
	if tag.wide ~= scale then
		tag.wide = scale
		tag:SetScale(scale)
		tag:ClearAllPoints()
		tag:SetPoint("TOP", pin.body, "BOTTOM", 0, -15 / scale)
	end
	local level = (Num(pin.level) or 0) + PIN_LEVELS - 1
	if tag:GetFrameLevel() ~= level then tag:SetFrameLevel(level) end
	tag:Show()
end

-- Wuber cuts the corners of a price tag for the scale it has when it is made, shown or given another height. In the middle of a zoom that
-- can be a tiny one: the corners then stay many times too large and cover the map, for a new scale alone cuts none anew. This does.
local function RefitTag(tag)
	if not (tag and tag.wuberShapes and T.PixelScale and tag:IsVisible()) then return end
	local k = T.PixelScale(tag)
	for _, shape in ipairs(tag.wuberShapes) do
		local cut = Num(shape.scale)
		if cut and abs(cut / k - 1) > 0.01 then shape:Fit() end
	end
end

local function RefitTags()
	if ns.RefitOld then ns.RefitOld() end
	for i = 1, shownGroups do RefitTag(groups[i].tag) end
	for _, pin in ipairs(Base.pins) do
		if pin:IsShown() then
			RefitTag(prices[pin])
			RefitTag(pin.tag)
		end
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

local function Near(a, b, radius)
	local dx, dy = a.x - b.x, a.y - b.y
	return dx * dx + dy * dy <= radius * radius
end

local function Regroup()
	local child = Base.Canvas()
	local w, h, s
	if child and Base.MapShown() and Base.PinsOn() then w, h, s = PinsMod.CanvasMetrics(child) end
	if not w then
		HideGroups(1)
		CloseList()
		if ns.DrawOld then ns.DrawOld() end
		return
	end
	-- fit: how large Wuber draws its pins on a map of this size; wide: the scale of the map's window
	local fit, wide = Base.MapFit()
	lastW, lastH, lastS, lastFit, lastWide = w, h, s, fit, wide
	local size = max(SMALLEST, fit)
	local radius, step = opt.radius * size, s * wide

	-- every pin that shows a driver, where it is on the screen. The chosen driver and your own pin stay by themselves
	local spots, alone = {}, {}
	for _, pin in ipairs(Base.pins) do
		if pin.key and pin.nx then
			HookPin(pin)
			if ns.Calm then ns.Calm(pin, pin.auraRing, pin.portal) end
			local d = not (pin.data and pin.data.own) and not pin.chosen and Base.Driver(pin.key)
			if d then
				-- (by the spot itself: Wuber lays drivers who stand on the very same one round it)
				spots[#spots + 1] = { pin = pin, driver = d, key = tostring(pin.key), near = 0, x = pin.nx * w * step, y = pin.ny * h * step }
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
			if Near(spots[i], spots[j], radius) then
				spots[i].near, spots[j].near = spots[i].near + 1, spots[j].near + 1
			end
		end
	end
	table.sort(spots, function(a, b)
		if a.near ~= b.near then return a.near > b.near end
		return a.key < b.key
	end)

	local level, moved = PinsLevel(child)
	local top = WuberOnly()
	if top then Layer(child) end
	local n = 0
	for i, spot in ipairs(spots) do
		if not spot.done then
			spot.done = true
			local members, x, y = { spot }, spot.x, spot.y
			if spot.near > 0 then
				for j = i + 1, #spots do
					local other = spots[j]
					if not other.done and Near(spot, other, radius) then
						members[#members + 1] = other
						x, y = x + other.x, y + other.y
					end
				end
			end
			if #members >= opt.minGroup then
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
				-- one size at every zoom, as Wuber's pins (offsets are in the marker's own scaled units); before its price is said (RefitTag)
				g:SetScale(size / step)
				Describe(g, members)
				g:ClearAllPoints()
				g:SetPoint("CENTER", child, "TOPLEFT", x / #members / size, -y / #members / size)
				if PutOn(g, child, top) then g.level = nil end
				local want = level + (top and PIN_LEVELS or 0) + PIN_LEVELS - 3 -- (glow, ring, body, price: the last one level with the top of a pin)
				if g.level ~= want then
					g.level = want
					g:SetFrameLevel(want)
					g.ring.frame:SetFrameLevel(want + 1)
					g.body:SetFrameLevel(want + 2)
					g.tag:SetFrameLevel(want + 3)
				end
				if ns.Calm then ns.Calm(g, g.ring) end
				g:Show()
				if g.open > 0 then g.ring:Start() else g.ring:Hide() end
			else
				alone[#alone + 1] = spot.pin
			end
		end
	end
	for _, pin in ipairs(alone) do
		if grouped[pin] then Ungroup(pin) end
		if PutOn(pin, child, top) then
			local was = pin.level
			pin.level = nil
			PinsMod.SetLevels(pin, was)
		end
		if moved then
			-- (over everything there is room for Wuber's own order: you at the bottom, the chosen driver on top)
			local over = top and (pin.chosen and 2 * PIN_LEVELS or not (pin.data and pin.data.own) and PIN_LEVELS) or 0
			PinsMod.SetLevels(pin, level + over)
		end
		PriceUnder(pin)
	end
	HideGroups(n + 1)
	shownGroups = n
	if ns.DrawOld then ns.DrawOld(child, w, h, size, step, radius, level, top) end
	RefitTags()
	-- (Wuber 3.0.2 filled the card of the pin under the mouse while the pins in groups were still up, and may have named them on it)
	local owner = T.TipOwner and T.TipOwner()
	if owner and owner.crowd then PinsMod.Tooltip(owner) end
	KeepList()
end

---------------------------------------------------------------------------
-- "Hide Wuber" on the map
---------------------------------------------------------------------------

local toggle
local CORNERS = { "BOTTOMRIGHT", "BOTTOMLEFT", "TOPRIGHT", "TOPLEFT" } -- (as Wuber counts them)

-- next to Wuber's own "Wuber only" button, in the corner that one is in: over it, or under it at the top
local function PlaceToggle()
	local only = type(M.OnlyPill) == "function" and M.OnlyPill()
	local corner = only and CORNERS[only.corner] or toggle.corner or CORNERS[1]
	if ns.PlaceStatus then ns.PlaceStatus(corner) end
	if toggle.corner == corner then return end
	toggle.corner = corner
	toggle:ClearAllPoints()
	toggle:SetPoint(corner, WorldMapFrame.ScrollContainer, corner, corner:find("LEFT") and 12 or -12, corner:find("BOTTOM") and 50 or -50)
end

local function PaintToggle()
	if not toggle then return end
	local words = Base.PinsOn() and L.hide or L.show
	if toggle.words ~= words then
		toggle.words = words
		toggle:SetLabel(words)
		toggle:SetWidth(math.ceil(T.FitWidth(toggle.label, words) + 30))
	end
	PlaceToggle()
end

local function EnsureToggle()
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if toggle or not sc then return end
	toggle = T.Pill(nil, L.hide, "dark", 120, 30) -- (made with no parent, as Wuber's own buttons on the map)
	toggle:SetParent(sc)
	T.Surface(toggle, "float", "BACKGROUND", -5)
	toggle:SetFrameLevel(min(9990, sc:GetFrameLevel() + 600))
	OnClick(toggle, function()
		W.Sound("click")
		M.SetShown(not Base.PinsOn()) -- (Wuber's own setting "Drivers on the world map")
	end)
	toggle:HookScript("OnEnter", function(self) Tip(self, Base.PinsOn() and L.hide or L.show, { L.hideTip }) end)
	toggle:HookScript("OnLeave", TipHide)
end

---------------------------------------------------------------------------
-- What stands over the pins
---------------------------------------------------------------------------

-- With "Wuber only" the pins lie over the buttons on the map and over Wuber's card by the cursor: those go above them for as long, and
-- back to the level Wuber gives them after it (its buttons: 600 over the map; .level of a button is the map's level, not its own).
local lifted = {}

local function Lift(f, level, usual)
	if type(f) ~= "table" then return end
	local on = WuberOnly()
	local want = on and level or lifted[f] and usual
	if want and f:GetFrameLevel() ~= want then f:SetFrameLevel(want) end
	lifted[f] = on or nil
end

local function ButtonLevel() return min(9990, WorldMapFrame.ScrollContainer:GetFrameLevel() + 600) end

local function LiftAll()
	local hover = type(MapMod.hover) == "table" and MapMod.hover or {}
	local usual, top = ButtonLevel(), Top()
	local child = Base.Canvas()
	if hover.tag then
		if child and PutOn(hover.tag, child, WuberOnly()) then lifted[hover.tag] = true end -- (its level is set again, either way)
		Lift(hover.tag, top + 60, hover.tag.level)
	end
	top = max(top + 70, usual)
	Lift(hover.button, top, usual)
	Lift(type(M.OnlyPill) == "function" and M.OnlyPill() or nil, top, usual)
	Lift(toggle, top, usual)
	Lift(ns.status, top, usual)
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
	if toggle then Safe("map groups button", PlaceToggle) end
	Safe("map groups levels", LiftAll)
	-- the ages in the open tooltip and list, once a second
	self.age = (self.age or 0) + 1
	if self.age * TICK >= 1 then
		self.age = 0
		if overGroup and overGroup:IsVisible() then Safe("map groups tip", GroupTip, overGroup) end
		if list and list:IsShown() and list.group then Safe("map groups list", FillStamp) end
		if ns.StatusTick then Safe("map groups status", ns.StatusTick) end
	end
	if not Base.PinsOn() then return end
	local child = Base.Canvas()
	if not child then return end
	local w, h, s = PinsMod.CanvasMetrics(child)
	if not w then return end
	local fit, wide = Base.MapFit()
	if w ~= lastW or h ~= lastH or s ~= lastS or fit ~= lastFit or wide ~= lastWide then Safe("map groups", Regroup) end
	Safe("map groups tags", RefitTags) -- (Wuber's tick, which scales its pins, may come after the regrouping)
end

local refresh = M.Refresh
function M.Refresh(...)
	if refresh(...) == true then return end -- (put off: Speed.lua)
	if not Base.MapShown() then return end
	if not ticker then
		ticker = NewFrame("Frame", WorldMapFrame)
		ticker:SetScript("OnUpdate", Tick)
	end
	Safe("map groups", Regroup)
	Safe("map groups button", function()
		EnsureToggle()
		if ns.PaintStatus then ns.PaintStatus() end
		PaintToggle()
		LiftAll()
	end)
end

-- An option has changed.
function ns.Changed()
	if not Base.MapShown() then return end
	if ns.DrawNow then ns.DrawNow() end
	Safe("map groups options", M.Refresh)
end

-- What Status.lua, loaded after this file, uses of it.
ns.kit = { Tip = Tip, TipHide = TipHide, OnClick = OnClick, Ago = Ago, PutOn = PutOn, RefitTag = RefitTag }
