-- Wuber MapGroups: unofficial companion addon for Wuber. License: GPL-3.0-only, see LICENSE.
--
-- Less work for Wuber on the world map (written against Wuber 3.0.0), applied from outside through its global table. Each part checks
-- that what it replaces is still there, so a changed Wuber only loses that part. The options are asked at every call:
--   smart  results that are asked for again and again are kept for a moment; what is seen stays the same
--   gap    seconds between two updates of the drivers (0: as Wuber)
--   still  nothing turns on the pins

local _, ns = ...
local opt = ns.opt
local W = Wuber
if type(W) ~= "table" or type(W.Mod) ~= "function" or type(W.Map) ~= "table" then return end
if (tonumber(tostring(W.VERSION):match("^(%d+)")) or 3) < 3 then return end -- (Wuber_MapGroups.lua says so in chat)

local VIEW_SETTLE = 0.3 -- seconds after the last pan or zoom of OpenMap until the pins are drawn anew
local LIST_TTL = 1      -- seconds the card by the cursor may use one sorted list
local NAMES = 2000      -- place names kept

local GetTime, After = GetTime, C_Timer.After
local M, Base = W.Map, W.Mod("UI.Map.Base")

---------------------------------------------------------------------------
-- Place names: made plain with four gsubs, several times for every driver, ten times a second with the mouse over a place
---------------------------------------------------------------------------

if type(W.NormPlace) == "function" and type(W.Str) == "function" then
	local plain, str = W.NormPlace, W.Str
	local names, count = {}, 0
	function W.NormPlace(text)
		local s = opt.smart and str(text) -- (nil for a secret value, which must not become a table's key)
		if not s then return plain(text) end
		local name = names[s]
		if not name then
			if count >= NAMES then names, count = {}, 0 end
			name = plain(s)
			names[s], count = name, count + 1
		end
		return name
	end
end

---------------------------------------------------------------------------
-- The card by the cursor: all drivers are sorted for it at each of the map's ten ticks a second
---------------------------------------------------------------------------

local sorted, sortedAt

if type(W.DriversSorted) == "function" and type(W.Safe) == "function" then
	local sort, safe = W.DriversSorted, W.Safe
	local inTick = false
	function W.DriversSorted()
		if not (inTick and opt.smart) then return sort() end
		local now = GetTime()
		if not sorted or now - sortedAt >= LIST_TTL then sorted, sortedAt = sort(), now end
		local list = {} -- (a copy: who asks may sort it another way)
		for i = 1, #sorted do list[i] = sorted[i] end
		return list
	end
	local function done(...)
		inTick = false
		return ...
	end
	function W.Safe(where, fn, ...)
		if where ~= "map tick" then return safe(where, fn, ...) end
		inTick = true
		return done(safe(where, fn, ...)) -- (it never raises an error)
	end
	local function forget() sorted = nil end
	W.Listen("DRIVERS", forget)
	W.Listen("SETTINGS", forget)
end

---------------------------------------------------------------------------
-- The glow of a pin: every driver is compared with every other at each redraw. One price, one answer
---------------------------------------------------------------------------

local glows -- a table only while the pins are drawn

if type(W.Prominence) == "function" and type(W.OrderPrice) == "function" and type(W.IsCreator) == "function" then
	local prominence = W.Prominence
	function W.Prominence(d)
		local list = W.DriverList
		if not glows or type(d) ~= "table" or d.state ~= "open" or d.creator or W.IsCreator(d.key)
			or type(list) == "table" and type(list.Quiet) == "function" and list.Quiet(d) then
			return prominence(d)
		end
		local key = W.OrderPrice(d) * 2 + (d.told and 1 or 0)
		local glow = glows[key]
		if not glow then
			glow = prominence(d)
			glows[key] = glow
		end
		return glow, false
	end
end

---------------------------------------------------------------------------
-- "The drivers have changed": up to ten times a second, and every list, the map and the nameplates are drawn anew
---------------------------------------------------------------------------

if type(W.DriversChanged) == "function" then
	local tell = W.DriversChanged
	local Beacons = W.Mod("Net.Beacons")
	local last, due = -100, false
	function W.DriversChanged()
		local wait = opt.gap - (GetTime() - last)
		if wait > 0 and type(Beacons.firstSoon) == "function" then
			local ok, soon = pcall(Beacons.firstSoon) -- (the open window waits for its first driver: at once)
			if ok and soon then wait = 0 end
		end
		if wait <= 0 then
			last = GetTime()
			return tell()
		end
		if due then return end
		due = true
		After(wait, function()
			due, last = false, GetTime()
			tell()
		end)
	end
end

---------------------------------------------------------------------------
-- Drawing the pins: at every step of a pan or zoom of OpenMap (about seven a second), and with every change among the drivers
---------------------------------------------------------------------------

local refresh = M.Refresh
if type(refresh) ~= "function" or not (Base.MapShown and Base.ShownMapID and Base.Stitched) then return end

local lastAt, due, hooked, taken
local steps = 0
local seen = {}

-- Has something changed that has to show at once: another map, a setting, the ride, the chosen driver?
local function Urgent()
	local db, ride = W.db or {}, type(W.ride) == "table" and W.ride or {}
	local urgent = false
	local function note(key, value)
		if seen[key] ~= value then seen[key], urgent = value, true end
	end
	note("map", Base.ShownMapID())
	note("stitched", Base.Stitched())
	note("pins", db.mapPins)
	note("only", db.mapOnly)
	note("focus", M.focus)
	note("ride", ride.state)
	note("driver", ride.driverKey)
	return urgent
end

-- The pins hang on the map and move with it, and Wuber's own tick handles the zoom: one redraw after the last step is enough.
local function TakeView()
	local api = OpenMapAPI
	if taken or type(api) ~= "table" or type(api.UnregisterCallback) ~= "function" or type(api.RegisterCallback) ~= "function" then return end
	taken = true
	pcall(api.UnregisterCallback, M, "OpenMap_ViewChanged")
	pcall(api.RegisterCallback, "Wuber_MapGroups", "OpenMap_ViewChanged", function()
		if not opt.smart then return W.Safe("map view", M.Refresh) end
		steps = steps + 1
		local step = steps
		After(VIEW_SETTLE, function()
			if step == steps and Base.MapShown() then W.Safe("map view", M.Refresh) end
		end)
	end)
end

local function Draw()
	lastAt, sorted = GetTime(), nil
	glows = opt.smart and {} or nil
	local ok, err = pcall(refresh)
	glows = nil
	TakeView() -- (Wuber signs up with OpenMap inside its first Refresh)
	if not ok then error(err, 0) end -- (whoever called reports it)
end

-- Returns true when the pins were left as they are, to be drawn a moment later.
function M.Refresh()
	if not hooked and WorldMapFrame then
		hooked = true
		WorldMapFrame:HookScript("OnHide", function() lastAt = nil end) -- (the next opening draws at once)
	end
	if not Base.MapShown() then
		Draw()
		lastAt = nil
		return
	end
	local wait = lastAt and opt.gap - (GetTime() - lastAt) or 0
	if Urgent() or wait <= 0 then return Draw() end
	if not due then
		due = true
		After(wait, function()
			due = false
			if Base.MapShown() then W.Safe("map redraw", M.Refresh) end
		end)
	end
	return true
end

-- The next Refresh draws, whatever the gap.
function ns.DrawNow() lastAt = nil end

W.Listen("SETTINGS", function() -- (told after Wuber's map, which may have been put off)
	if due and Base.MapShown() then
		ns.DrawNow()
		W.Safe("map settings", M.Refresh)
	end
end)

---------------------------------------------------------------------------
-- Pins that stand still: the light that runs round each, and the portal in it
---------------------------------------------------------------------------

local ringDone

-- Every ring of Wuber (also a group's) has this one class: Start shows it, Dark takes its light away.
local function HookRings(ring)
	ringDone = true
	local class = getmetatable(ring)
	class = class and class.__index
	if type(class) ~= "table" or type(class.Start) ~= "function" or type(class.Dark) ~= "function" then return end
	local start = class.Start
	function class:Start()
		if not (opt.still and self.wuberGroupsMap) then return start(self) end
		if self.up and self.wantTurn and not self.turning then return end
		self.wantTurn, self.up = true, true
		self.frame:Show()
		self:Dark()
	end
end

-- For a pin of the map, or a group: moves or stands still, as the option says.
function ns.Calm(pin, ring, portal)
	if type(ring) ~= "table" then return end
	if not ringDone then HookRings(ring) end
	ring.wuberGroupsMap = true -- (the rings on the flight map stay Wuber's)
	if (pin.wuberGroupsStill or false) == opt.still then return end
	pin.wuberGroupsStill = opt.still
	if ring.up and ring.wantTurn then ring:Start() end
	if portal and portal.Stop and portal.Play then
		if opt.still then portal:Stop() else portal:Play() end
	end
end
