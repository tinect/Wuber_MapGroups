-- Wuber MapGroups: unofficial companion addon for Wuber. License: GPL-3.0-only, see LICENSE.
--
-- What the map knows, and how old it is (written against Wuber 3.0.3):
--   status  a button over "Hide Wuber": how many drivers, when one was last heard, whether Wuber is looking; a click asks them now
--   old     drivers Wuber has dropped, in grey with their age, where no driver heard lately stands
-- With the map and its window closed Wuber leaves its channel after two minutes, and its list runs empty a few minutes later. A map opened
-- after that says nothing until somebody answers.

local _, ns = ...
local opt, kit = ns.opt, ns.kit
if not kit then return end -- (Wuber_MapGroups.lua has said why)

local W = Wuber
local M, T = W.Map, W.Theme
local Base, PinsMod, Net, Disc = W.Mod("UI.Map.Base"), W.Mod("UI.Map.Pins"), W.Mod("Net.Base"), W.Mod("Net.Discovery")
local Num, Str, Safe = W.Num, W.Str, W.Safe
local max, min, ceil = math.max, math.min, math.ceil

local KEEP = 1800     -- seconds a driver is remembered after their last word
local LISTENED = 600  -- seconds in the channel after which nobody old is shown: an open driver speaks at least every nine minutes
local REFUSED = 1800  -- seconds a refusal by the game is told of (so long Wuber passes over such a channel)
local ASK_REST = 30   -- seconds between two clicks that ask (Wuber itself: 20)
local ASK_LOOK = 10   -- seconds after such a click in which answers are waited for
local NOTE_WAIT = 1   -- seconds after a change among the drivers until they are written down
local REDRAW = 10     -- seconds between two looks at the ages of the old ones
local SIZE = 0.8      -- of a group's marker
local TIP_ROWS = 8

local L = GetLocale() == "deDE" and {
	title = "Stand der Fahrerdaten",
	drivers = "%d Fahrer", heard = "letzte Meldung vor %s", as = "Stand: vor %s",
	looking = "Suche Fahrer ...", again = "suche neu ...", none = "Keine Fahrer gefunden", looked = "zuletzt gesucht vor %s", never = "Noch nicht gesucht",
	combat = "keine Suche im Kampf", instance = "keine Suche in Instanzen", ride = "keine Suche während der Fahrt", send = "Wuber kann gerade nicht senden",
	live = "Live verbunden: Neue Fahrer erscheinen von selbst, solange die Karte offen ist.",
	off = "Noch nicht live verbunden: Neue Fahrer erscheinen nur, wenn Wuber sucht.",
	refused = "Der Spielserver lässt Wuber gerade keine Live-Verbindung aufbauen. Wuber fragt Fahrer deshalb einzeln: Das dauert länger, und es können welche fehlen.",
	grey = "Grau: %d Fahrer von früher, vielleicht nicht mehr da.",
	nobody = "Wuber ist noch nicht verbunden und kennt niemanden, den es fragen kann.",
	click = "Klick: jetzt suchen", rest = "Wieder möglich in %d s",
	oldTitle = "%s (ältere Daten)", row = "%s  ·  %s  ·  vor %s", more = "und %d weitere",
	maybe = "Vielleicht nicht mehr da oder jetzt teurer.", open = "Klick: %s in Wuber öffnen",
} or {
	title = "Age of the driver data",
	drivers = "%d drivers", heard = "last heard %s ago", as = "Data: %s old",
	looking = "Looking for drivers ...", again = "looking again ...", none = "No drivers found", looked = "last looked %s ago", never = "Not looked yet",
	combat = "no search in combat", instance = "no search in instances", ride = "no search during a ride", send = "Wuber can't send right now",
	live = "Live: new drivers appear by themselves while the map is open.",
	off = "Not live yet: new drivers only appear when Wuber searches.",
	refused = "The game server is not letting Wuber go live right now. Wuber asks drivers one by one instead: that takes longer, and some may be missing.",
	grey = "Grey: %d drivers from earlier, who may be gone.",
	nobody = "Wuber is not connected yet and knows nobody to ask.",
	click = "Click: search now", rest = "Possible again in %d s",
	oldTitle = "%s (older data)", row = "%s  ·  %s  ·  %s ago", more = "and %d more",
	maybe = "They may be gone, or ask more by now.", open = "Click: open %s in Wuber",
}

---------------------------------------------------------------------------
-- The drivers of the last half hour. Saved per character, so by the wall clock: GetTime may start anew
---------------------------------------------------------------------------

local function Wall(at) return time() - (GetTime() - at) end

local function Old()
	if type(WuberMapGroupsOld) ~= "table" then WuberMapGroupsOld = {} end
	return WuberMapGroupsOld
end

local function Closed(key, at)
	local ring = W.Mod("Net.RingList")
	local x = type(ring.saidXAt) == "function" and Num(ring.saidXAt(key))
	return x and Wall(x) >= at - 1 or false
end

local function Note()
	local old = Old()
	for key, d in pairs(W.drivers) do
		local heard = type(d) == "table" and Num(d.heard)
		if type(key) == "string" and key ~= W.myKey and heard then
			if d.state == "paused" or not (Str(d.name) and Str(d.dest)) then
				old[key] = nil
			else
				old[key] = { name = d.name, dest = d.dest, price = Num(d.price), mapID = Num(d.mapID), x = Num(d.x), y = Num(d.y), at = Wall(heard) }
			end
		end
	end
	local now = time()
	for key, row in pairs(old) do
		local at = type(row) == "table" and Num(row.at)
		-- (a time ahead: the computer's clock was set back)
		if not at or now - at > KEEP or at > now + 60 or not (Str(row.name) and Str(row.dest)) or not W.drivers[key] and Closed(key, at) then old[key] = nil end
	end
end

-- (a second later: Wuber tells of a driver who closed before it has written down that they did)
local due = false
W.Listen("DRIVERS", function()
	if due then return end
	due = true
	C_Timer.After(NOTE_WAIT, function()
		due = false
		Safe("map groups old", Note)
	end)
end)

local listening -- since when this client has been in the channel with the map open

-- Those to be shown, the one heard last first.
local function Gone()
	local out, now = {}, time()
	if not opt.old or listening and GetTime() - listening >= LISTENED then return out end
	for key, row in pairs(Old()) do
		local at = type(row) == "table" and Num(row.at)
		if at and now - at <= KEEP and not W.drivers[key] and not W.IsHidden(key) and not Closed(key, at)
			and not (type(Net.away) == "function" and Net.away(key, GetTime())) then
			out[#out + 1] = { key = key, row = row, at = at }
		end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	return out
end

---------------------------------------------------------------------------
-- Their markers
---------------------------------------------------------------------------

local marks, used = {}, 0

local function MarkTip(g)
	local now, lines = time(), {}
	for i = 1, min(#g.members, TIP_ROWS) do
		local m = g.members[i]
		lines[i] = { L.row:format(W.ShowName(m.row.name, "driver", "as"), m.row.price and W.Money(m.row.price) or "?", kit.Ago(now - m.at)), "white" }
	end
	if #g.members > TIP_ROWS then lines[#lines + 1] = { L.more:format(#g.members - TIP_ROWS), "muted" } end
	lines[#lines + 1] = { L.maybe, "muted" }
	lines[#lines + 1] = { L.open:format(W.PlaceLabel(g.place)), "glow" }
	kit.Tip(g, L.oldTitle:format(W.PlaceLabel(g.place)), lines)
end

local function MarkHover(g, on)
	if (g.over or false) == on then return end
	g.over = on
	PinsMod.Under(g, on) -- (Wuber's card by the cursor stays away, as on a pin)
	if on then MarkTip(g) else kit.TipHide(g) end
end

local function NewMark(parent)
	local g = Base.NewFrame("Button", parent)
	g:Hide()
	g:SetSize(Base.PIN, Base.PIN)
	Base.Pic(g, nil, "circle", Base.PIN + 2, "BORDER", 1):SetVertexColor(0, 0, 0, 0.7)
	Base.Pic(g, nil, "circle", Base.PIN, "ARTWORK", 0):SetVertexColor(0.55, 0.55, 0.55, 1)
	Base.Pic(g, nil, "circle", Base.PIN - 3, "ARTWORK", 1):SetVertexColor(0.1, 0.1, 0.1, 1)
	g.count = T.Text(g, "sub", "white", "CENTER", "bold")
	g.count:SetPoint("CENTER")
	g.count:SetTextColor(0.75, 0.75, 0.75, 1)
	g.tag = PinsMod.PriceTag(g)
	g.tag:SetPoint("TOP", g, "BOTTOM", 0, -3)
	g.tag.text:SetTextColor(0.75, 0.75, 0.75, 1)
	g:SetAlpha(0.85)
	g:SetScript("OnEnter", function(self) Safe("map groups tip", MarkHover, self, true) end)
	g:SetScript("OnLeave", function(self) Safe("map groups tip", MarkHover, self, false) end)
	g:HookScript("OnHide", function(self) Safe("map groups tip", MarkHover, self, false) end)
	kit.OnClick(g, function(self) M.BookPlace(self.place) end)
	return g
end

local function HideMarks(from)
	for i = from, used do marks[i]:Hide() end
	used = min(used, from - 1)
end

local at = {} -- how the map was grouped last

-- child: the map's canvas; size: a group's scale; step: a canvas unit on the screen; level, top: as the groups have them (top: "Wuber only")
local function DrawOld()
	local child, w, h, size, step, radius = at.child, at.w, at.h, at.size, at.step, at.radius
	if not child then return HideMarks(1) end
	local gone, spots, live = Gone(), {}, {}
	local shown, stitched = Base.ShownMapID(), Base.Stitched()
	if not shown then return HideMarks(1) end
	if #gone > 0 then
		for _, pin in ipairs(Base.pins) do
			if pin.key and pin.nx then live[#live + 1] = { x = pin.nx * w * step, y = pin.ny * h * step } end
		end
	end
	local function near(list, x, y)
		for _, s in ipairs(list) do
			if (s.x - x) ^ 2 + (s.y - y) ^ 2 <= radius * radius then return s end
		end
	end
	for _, m in ipairs(gone) do
		local mapID, x, y = Base.Stand(m.row)
		if mapID then x, y = (stitched and Base.OpenMapPos or Base.BlizzardPos)(mapID, x, y, shown) end
		if mapID and x and y then
			x, y = x * w * step, y * h * step
			if not near(live, x, y) then
				local spot = near(spots, x, y)
				if not spot then
					spot = { x = x, y = y, members = {} }
					spots[#spots + 1] = spot
				end
				spot.members[#spot.members + 1] = m
			end
		end
	end
	local scale = size * SIZE
	for i, spot in ipairs(spots) do
		local g = marks[i]
		if not g then
			g = NewMark(child)
			marks[i] = g
		end
		g.members, g.place = spot.members, spot.members[1].row.dest
		g:SetScale(scale / step)
		g.count:SetText(#spot.members)
		g.tag:Say(kit.Ago(time() - spot.members[1].at))
		g:ClearAllPoints()
		g:SetPoint("CENTER", child, "TOPLEFT", spot.x / scale, -spot.y / scale)
		if kit.PutOn(g, child, at.top) then g.level = nil end
		if g.level ~= at.level then
			g.level = at.level
			g:SetFrameLevel(at.level)
			g.tag:SetFrameLevel(at.level + 1)
		end
		g:Show()
		kit.RefitTag(g.tag)
		if g.over then MarkTip(g) end
	end
	HideMarks(#spots + 1)
	used = #spots
end

-- After Wuber's pins were grouped (child nil: there is no map to draw on).
function ns.DrawOld(child, w, h, size, step, radius, level, top)
	at.child, at.w, at.h, at.size, at.step, at.radius, at.level, at.top = child, w, h, size, step, radius, level, top
	DrawOld()
end

function ns.RefitOld()
	for i = 1, used do kit.RefitTag(marks[i].tag) end
end

---------------------------------------------------------------------------
-- The status
---------------------------------------------------------------------------

local askedAt, restTill
local status

-- Why nobody can be asked now, or nil. (Wuber's own search on the map keeps still then as well)
local function Barred()
	if W.RideActive and W.RideActive() then return L.ride end
	if W.InCombat() then return L.combat end
	if W.InInstance and W.InInstance() then return L.instance end
	if type(W.net) == "table" and W.net.cantSend then return L.send end
	return nil
end

local function Looking()
	if askedAt and GetTime() - askedAt < ASK_LOOK then return true end
	return type(Disc.mapBegun) == "function" and Disc.mapBegun() == true
end

-- When drivers were last looked for: by the map, by Wuber's window or round, by a click here.
local function LookedAt()
	local last = askedAt or -1
	last = max(last, type(Disc.mapLookAt) == "function" and Num(Disc.mapLookAt()) or -1)
	last = max(last, type(Disc.round) == "table" and Num(Disc.round.lastFull) or -1)
	return last > 0 and last or nil
end

local function Live()
	local n, newest = 0, nil
	for key, d in pairs(W.drivers) do
		if key ~= W.myKey and type(d) == "table" and not W.IsHidden(key) then
			n = n + 1
			local heard = Num(d.heard)
			if heard then newest = max(newest or heard, heard) end
		end
	end
	return n, newest
end

local function Words()
	local n, newest = Live()
	local looking, barred = Looking(), Barred()
	if n > 0 then
		return L.drivers:format(n) .. (newest and "  ·  " .. L.heard:format(kit.Ago(GetTime() - newest)) or "")
	end
	local gone = Gone()
	local looked = LookedAt()
	local doing = barred or looking and (gone[1] and L.again or L.looking)
	if gone[1] then
		local stand = L.as:format(kit.Ago(time() - gone[1].at))
		return doing and stand .. "  ·  " .. doing or stand
	end
	if doing then return doing end
	return looked and L.none .. "  ·  " .. L.looked:format(kit.Ago(GetTime() - looked)) or L.never
end

local function Rest() return restTill and restTill > GetTime() and ceil(restTill - GetTime()) or nil end

-- The game answers a join of a channel with a notice of its own; a refusal says no reason.
local refusedAt
local notices = CreateFrame("Frame")
notices:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE")
notices:SetScript("OnEvent", function(_, _, kind, _, _, full, _, _, _, _, base)
	kind, base = Str(kind), Str(base)
	local name = base and base ~= "" and base or Str(full)
	if kind == "NOT_ALLOWED_IN_CHANNEL" and name and name:lower():gsub("^%d+%.%s*", ""):find("^wuber") then refusedAt = GetTime() end
end)

local function Connection()
	if W.OnNetwork and W.OnNetwork() then return L.live end
	return refusedAt and GetTime() - refusedAt < REFUSED and L.refused or L.off
end

local function StatusTip()
	local lines = { { status.words, "white" }, { Connection(), "muted" } }
	local looked, gone, rest = LookedAt(), #Gone(), Rest()
	if looked then lines[#lines + 1] = { L.looked:format(kit.Ago(GetTime() - looked)), "muted" } end
	if gone > 0 then lines[#lines + 1] = { L.grey:format(gone), "muted" } end
	local barred = Barred()
	lines[#lines + 1] = barred and { barred, "amber" } or rest and { L.rest:format(rest), "muted" } or { L.click, "glow" }
	kit.Tip(status, L.title, lines)
end

local function Paint()
	if not status then return end
	local on = opt.status and Base.PinsOn()
	status:SetShown(on)
	if not on then return end
	local words = Words()
	if status.words ~= words then
		status.words = words
		status:SetLabel(words)
		local wide = ceil(T.FitWidth(status.label, words) + 30)
		-- (the seconds count up: the button does not breathe with every digit)
		if not status.wide or wide > status.wide or wide < status.wide - 20 then
			status.wide = wide
			status:SetWidth(wide)
		end
	end
	if status.over then StatusTip() end
end

-- Wuber's own "Ping drivers": a question over the channel, and whispers to drivers it knows, within its own limits.
local function Ask()
	if Barred() or Rest() or type(W.Ping) ~= "function" then return end
	W.Sound("click")
	local sent, why = W.Ping()
	if sent then
		askedAt, restTill = GetTime(), GetTime() + ASK_REST
	elseif Num(why) then
		restTill = GetTime() + why
	elseif type(W.UI.Toast) == "function" then
		W.UI.Toast(L.nobody, "warn") -- (not in the channel, and no driver to whisper to)
	end
	Paint()
end

function ns.PlaceStatus(corner)
	if not status or status.corner == corner then return end
	status.corner = corner
	status:ClearAllPoints()
	status:SetPoint(corner, WorldMapFrame.ScrollContainer, corner, corner:find("LEFT") and 12 or -12, corner:find("BOTTOM") and 88 or -88)
end

function ns.PaintStatus()
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if not status and sc and opt.status then
		status = T.Pill(nil, "", "dark", 120, 30) -- (made as the hide button is)
		status:SetParent(sc)
		T.Surface(status, "float", "BACKGROUND", -5)
		status:SetFrameLevel(min(9990, sc:GetFrameLevel() + 600))
		kit.OnClick(status, Ask)
		status:HookScript("OnEnter", function(self)
			self.over = true
			Safe("map groups status", StatusTip)
		end)
		local function leave(self)
			self.over = false
			kit.TipHide(self)
		end
		status:HookScript("OnLeave", leave)
		status:HookScript("OnHide", leave)
		ns.status = status
	end
	Paint()
end

-- Once a second while the map is open.
local looks = 0
function ns.StatusTick()
	if W.OnNetwork and W.OnNetwork() then listening = listening or GetTime() else listening = nil end
	Paint()
	looks = looks + 1
	if looks >= REDRAW then
		looks = 0
		DrawOld()
	end
end

-- (closed: Wuber leaves the channel in a while, unseen from here)
WorldMapFrame:HookScript("OnHide", function() listening = nil end)
