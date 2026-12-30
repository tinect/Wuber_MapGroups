-- Wuber MapGroups: unofficial companion addon for Wuber. License: GPL-3.0-only, see LICENSE.
--
-- The options, in the game's own settings (Options > AddOns). ns.opt[key] is always the value in force; every change applies at once.

local NAME, ns = ...

local OPTIONS = { -- in the order they are shown; from, to, step: a slider, else a checkbox
	{ head = "map" },
	{ key = "radius", default = 50, from = 30, to = 100, step = 5, unit = "%d px" }, -- (a group with its ring is 48 wide on a large map)
	{ key = "minGroup", default = 2, from = 2, to = 10, step = 1, unit = "%d" },
	{ key = "rows", default = 12, from = 5, to = 20, step = 1, unit = "%d" },
	{ key = "prices", default = true },
	{ key = "status", default = true },
	{ key = "old", default = true },
	{ head = "speed" },
	{ key = "smart", default = true },
	{ key = "gap", default = 0, from = 0, to = 2, step = 0.5, unit = "%.1f s" },
	{ key = "still", default = false },
}

local TEXT = GetLocale() == "deDE" and {
	map = "Karte", speed = "Leistung", off = "wie Wuber", default = "Standard: %s", yes = "an", no = "aus",
	radius = { "Abstand zum Gruppieren", "Fahrer, deren Icons auf dem Bildschirm so nah beieinander liegen, werden eine Gruppe." },
	minGroup = { "Gruppe ab so vielen Fahrern", "Weniger Fahrer bleiben einzelne Icons." },
	rows = { "Zeilen in der Fahrerliste", "Weitere Fahrer erreichst du mit dem Mausrad." },
	prices = { "Preis unter einzelnen Fahrern", "Zeigt den Preis auch unter offenen Fahrern ohne Gruppe." },
	status = { "Stand der Daten anzeigen", "Zeigt auf der Karte, wie viele Fahrer Wuber kennt, wann zuletzt einer zu hören war und ob gesucht wird. Ein Klick darauf sucht sofort." },
	old = { "Ältere Fahrer in Grau", "Zeigt Fahrer, die Wuber nicht mehr führt, bis zu 30 Minuten nach ihrer letzten Meldung, mit deren Alter. Sie sind vielleicht nicht mehr da." },
	smart = { "Unnötige Arbeit sparen", "Wuber rechnet auf der Karte vieles mehrfach aus. Das Addon merkt sich die Ergebnisse kurz und zeichnet beim Verschieben von OpenMap erst danach neu. Die Karte sieht gleich aus." },
	gap = { "Fahrer höchstens alle ... aktualisieren", "Bremst Wubers Aktualisierung bei vielen Fahrern. Karte, Listen und Namensplaketten hinken dann bis zu so lange hinterher. Wuber selbst: Karte bis zu 2×, Fahrerliste meist 1× pro Sekunde." },
	still = { "Icons ohne Drehung", "Das Licht um die Icons und das Portal darin stehen auf der Karte still." },
} or {
	map = "Map", speed = "Performance", off = "as Wuber", default = "Default: %s", yes = "on", no = "off",
	radius = { "Grouping distance", "Drivers whose icons are this close on the screen become one group." },
	minGroup = { "Drivers needed for a group", "Fewer drivers stay single icons." },
	rows = { "Rows in the driver list", "The mouse wheel reaches the others." },
	prices = { "Price under single drivers", "Also shows the price under open drivers who are in no group." },
	status = { "Show the age of the data", "Shows on the map how many drivers Wuber knows, when one was last heard and whether it is looking. A click on it searches at once." },
	old = { "Older drivers in grey", "Shows drivers Wuber no longer lists for up to 30 minutes after they were last heard, with their age. They may be gone." },
	smart = { "Skip needless work", "Wuber works many things out again and again on the map. The addon keeps the results for a moment, and redraws after OpenMap was moved, not during it. The map looks the same." },
	gap = { "Update drivers at most every", "Slows Wuber's updates down when there are many drivers. The map, lists and nameplates can then be this far behind. Wuber itself: the map up to twice, the driver list usually once a second." },
	still = { "Icons without rotation", "The light round the icons and the portal in them stand still on the map." },
}

local opt = {}
ns.opt = opt
for _, o in ipairs(OPTIONS) do
	if o.key then opt[o.key] = o.default end
end

-- a stored value that still makes sense, or nil
local function Valid(o, value)
	if type(value) ~= type(o.default) then return nil end
	if o.from and not (value >= o.from and value <= o.to) then return nil end
	return value
end

-- a value in words, as the slider and the tooltip show it
local function Say(o, value)
	if not o.from then return value and TEXT.yes or TEXT.no end
	return value == 0 and TEXT.off or o.unit:format(value)
end

local function Set(o, value)
	value = Valid(o, value)
	if value == nil or opt[o.key] == value then return end
	opt[o.key] = value
	if value == o.default then value = nil end
	WuberMapGroupsDB[o.key] = value
	if ns.Changed then ns.Changed() end
end

local function Register()
	local S = Settings
	if type(S) ~= "table" or not (S.RegisterVerticalLayoutCategory and S.RegisterProxySetting and S.RegisterAddOnCategory) then return end
	local category, layout = S.RegisterVerticalLayoutCategory("Wuber MapGroups")
	for _, o in ipairs(OPTIONS) do
		if o.head then
			if layout and CreateSettingsListSectionHeaderInitializer then
				layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(TEXT[o.head]))
			end
		else
			local name = TEXT[o.key][1]
			local tip = TEXT[o.key][2] .. "\n\n" .. TEXT.default:format(Say(o, o.default))
			local setting = S.RegisterProxySetting(category, "WUBER_MAPGROUPS_" .. o.key:upper(),
				o.from and S.VarType.Number or S.VarType.Boolean, name, o.default,
				function() return opt[o.key] end, function(value) Set(o, value) end)
			if o.from then
				local slider = S.CreateSliderOptions(o.from, o.to, o.step)
				slider:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value) return Say(o, value) end)
				S.CreateSlider(category, setting, slider, tip)
			else
				S.CreateCheckbox(category, setting, tip)
			end
		end
	end
	S.RegisterAddOnCategory(category)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
	if name ~= NAME then return end
	self:UnregisterEvent("ADDON_LOADED")
	if type(WuberMapGroupsDB) ~= "table" then WuberMapGroupsDB = {} end
	for _, o in ipairs(OPTIONS) do
		local value = o.key and Valid(o, WuberMapGroupsDB[o.key])
		if value ~= nil and o.key then opt[o.key] = value end
	end
	Register()
end)
