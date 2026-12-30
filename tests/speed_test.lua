-- The options, and what Speed.lua saves (after stub.lua).

-- options: stored ones are read once the addon is loaded, nonsense is left out
local registered, shown, tips = {}, nil, {}
Settings = { VarType={Number="number",Boolean="boolean"},
  RegisterVerticalLayoutCategory=function(n) shown=n return {}, {AddInitializer=function() end} end,
  RegisterProxySetting=function(_,var,kind,name,default,get,set) assert(type(default)==kind and #name>0) registered[var]={get=get,set=set,var=var} return registered[var] end,
  CreateSliderOptions=function() return {SetLabelFormatter=function(_,_,f) assert(f(50) and f(0)=="wie Wuber") end} end,
  CreateSlider=function(_,s,_,tip) tips[s.var]=tip end, CreateCheckbox=function(_,s,tip) tips[s.var]=tip end, RegisterAddOnCategory=function() end }
MinimalSliderWithSteppersMixin={Label={Right=1}}
WuberMapGroupsDB={radius=60,minGroup="x",gap=99}
ns.Load("Wuber_MapGroups")
assert(shown=="Wuber MapGroups" and ns.opt.radius==60 and ns.opt.minGroup==2 and ns.opt.gap==0)
for key,words in pairs{RADIUS="50 px",MINGROUP="2",ROWS="12",PRICES="an",SMART="an",GAP="wie Wuber",STILL="aus"} do
  local tip=tips["WUBER_MAPGROUPS_"..key] assert(tip:sub(-#words-12)=="\n\nStandard: "..words,key..": "..tip) end
local function set(key,v) registered["WUBER_MAPGROUPS_"..key:upper()].set(v) assert(ns.opt[key]==v,key) end
set("radius",50) assert(WuberMapGroupsDB.radius==nil, "a default is not stored")

local count={sort=0,norm=0,glow=0,told=0}
local sort=W.DriversSorted function W.DriversSorted() count.sort=count.sort+1 return sort() end
function W.NormPlace(t) count.norm=count.norm+1 return t:lower() end
function W.OrderPrice(d) return d.price end function W.IsCreator() return false end
function W.Prominence() count.glow=count.glow+1 return 0.5,false end
function W.DriversChanged() count.told=count.told+1 fire("DRIVERS") end
local view={} OpenMapAPI={major=1,RegisterCallback=function(o,_,f) view[o]=f end,UnregisterCallback=function(o) view[o]=nil end}
local drawn=0 local draw=W.Map.Refresh function W.Map.Refresh(...) drawn=drawn+1 return draw(...) end
own("Speed") own("Wuber_MapGroups")
for i=1,30 do W.drivers["d"..i]={key="d"..i,name="d"..i,heard=clock,dest="Gadgetzan",price=i%3*100+100,state="open",mapID=1446,x=0.1+i*0.025,y=0.5} end
C_Map={}
WorldMapFrame.shown=true
W.Map.Refresh()
local pins=mods["UI.Map.Base"].pins
assert(#pins>=30)

-- place names, glow, the sorted list
assert(W.NormPlace("Gadgetzan")=="gadgetzan" and W.NormPlace("Gadgetzan")=="gadgetzan" and count.norm==1)
assert(count.glow==3,"glow asked "..count.glow)
count.sort=0
for _=1,5 do W.Safe("map tick",function() assert(#W.DriversSorted()==30) end) end assert(count.sort==1)
fire("DRIVERS") W.Safe("map tick",W.DriversSorted) assert(count.sort>=2)
W.DriversSorted() local before=count.sort W.DriversSorted() assert(count.sort==before+1,"outside the tick it is always sorted anew")

-- a pan of OpenMap: one redraw, after it
assert(view.Wuber_MapGroups and not view[W.Map])
pass(1) drawn=0 for _=1,7 do view.Wuber_MapGroups() pass(0.1) end assert(drawn==0) pass(0.3) assert(drawn==1,"drawn "..drawn)
set("smart",false) drawn=0 for _=1,7 do view.Wuber_MapGroups() end assert(drawn==7)
count.norm=0 W.NormPlace("Gadgetzan") assert(count.norm==1)
set("smart",true)

-- the gap: off, then one second
count.told=0 for _=1,5 do W.DriversChanged() end assert(count.told==5)
set("gap",1) pass(2) count.told=0 for _=1,9 do W.DriversChanged() pass(0.1) end assert(count.told==1,"told "..count.told) pass(1) assert(count.told==2)
pass(2) drawn=0 for _=1,5 do W.Map.Refresh() end assert(drawn==1) pass(1) assert(drawn==2)
W.db.mapOnly=true W.Map.Refresh() assert(drawn==3,"a click shows at once") W.db.mapOnly=nil W.Map.Refresh()
drawn=0 W.Map.Refresh() assert(drawn==0) fire("SETTINGS") assert(drawn>=1)
set("gap",0) pass(5)

-- pins that stand still, and turn again
local p for _,q in ipairs(pins) do if q.shown and q.key then p=q end end
assert(p.auraRing.turning and not p.portal.still)
set("still",true) for _,q in ipairs(pins) do if q.key then assert(not q.auraRing.turning and q.portal.still and (not q.shown or q.auraRing.up)) end end
W.Map.Refresh() assert(not p.auraRing.turning)
set("still",false) assert(p.auraRing.turning and not p.portal.still)

-- the options of the groups
local function price(q) for _,k in ipairs(q.kids) do if k.said and k~=q.tag and k.shown then return k end end end
local function single() for _,q in ipairs(pins) do if q.shown and q.key then return q end end end
set("radius",30) p=single() assert(p and price(p)) set("prices",false) assert(not price(p)) set("prices",true) assert(price(p))
local function groupCount() local n=0 for _,k in ipairs(canvas.kids) do if k.drivers and k.shown then n=n+1 end end return n end
set("radius",100) assert(groupCount()>0) set("minGroup",10) assert(groupCount()==0) set("minGroup",2) assert(groupCount()>0)
