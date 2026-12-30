-- Wuber MapGroups: unofficial companion addon for Wuber. License: GPL-3.0-only, see LICENSE.
--
-- Keeps Wuber's drivers over a /reload or a short relog (written against Wuber 2.9.33). Wuber starts with an empty list each
-- time and needs minutes to hear everybody again.
-- Every row keeps the time its driver was last heard, so Wuber's own rule drops it when it would have without the reload:
-- 150 s after a word on a channel, 660 s after a whisper. Nobody is listed longer than that.

local W = Wuber
if type(W) ~= "table" or type(W.Mod) ~= "function" then return end

local Beacons, Base = W.Mod("Net.Beacons"), W.Mod("Net.Base")

local TIMES = { "heard", "whisperAt", "chanAt", "dangerAt", "glowRoseAt" } -- by GetTime, which may start anew
-- Not kept: what Wuber works out from things it forgets itself (the price order's memory, the end of the WUBER HOUR)
local SKIP = { orderPrice = true, wuberHour = true }

local restored = false

local function Save()
	if not restored then return end -- (never got to read the last one: it stays)
	local rows = {}
	for key, d in pairs(W.drivers) do
		-- (told: known from another driver's list only; Wuber drops such a row unless it got that list itself)
		if type(key) == "string" and type(d) == "table" and not d.told and type(d.heard) == "number" then
			local row = {}
			for k, v in pairs(d) do
				local kind = type(v)
				if type(k) == "string" and not SKIP[k] and (kind == "string" or kind == "number" or kind == "boolean") then row[k] = v end
			end
			rows[key] = row
		end
	end
	WuberMapGroupsCache = { version = W.VERSION, clock = GetTime(), wall = time(), rows = rows }
end

local function Restore()
	restored = true
	local saved = WuberMapGroupsCache
	WuberMapGroupsCache = nil
	if type(saved) ~= "table" or type(saved.rows) ~= "table" or saved.version ~= W.VERSION then return end
	if type(saved.clock) ~= "number" or type(saved.wall) ~= "number" or time() < saved.wall then return end
	if type(Beacons.list) ~= "function" or type(W.ExpireDrivers) ~= "function" then return end
	local now = GetTime()
	-- from the clock of then to the one of now, the time in between counted
	local shift = now - (time() - saved.wall) - saved.clock
	local unreached = type(Base.fb) == "table" and Base.fb.unreached or {}
	for key, d in pairs(saved.rows) do
		if type(d.heard) == "number" and not W.HeardDriver(key) and not W.IsHidden(key) and not unreached[key] then
			for _, k in ipairs(TIMES) do
				if type(d[k]) == "number" then d[k] = math.min(now, d[k] + shift) end
			end
			Beacons.list(key, d) -- (Wuber's one way onto the list)
		end
	end
	W.ExpireDrivers() -- (whoever is too long unheard by Wuber's rule goes at once)
	if type(W.DriversChanged) == "function" then W.DriversChanged() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT") -- (also comes with a /reload)
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGOUT" then
		Save()
	else
		C_Timer.After(0, function() W.Safe("driver cache", Restore) end) -- (Wuber's own login work is through then)
	end
end)
