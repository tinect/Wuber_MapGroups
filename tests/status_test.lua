-- The status button and the older drivers in grey (after stub.lua).
local wall=1000000 function time() return wall+clock end
local online,combat,begun,look,pings,answer=false,false,false,-1000,0,{true}
W.OnNetwork=function() return online end W.InCombat=function() return combat end W.InInstance=function() return false end W.RideActive=function() return false end
W.IsHidden=function(k) return k=="hid" end W.Ping=function() pings=pings+1 return unpack(answer) end
local closed,away={},{}
mods["Net.RingList"]={saidXAt=function(k) return closed[k] end} mods["Net.Base"]={away=function(k) return away[k]==true end}
mods["Net.Discovery"]={mapBegun=function() return begun end,mapLookAt=function() return look end,round={lastFull=-1000}}
clock=5000
own("Speed") own("Wuber_MapGroups") local notices make=CreateFrame CreateFrame=function(...) local f=make(...) notices=notices or f return f end own("Status") CreateFrame=make
WorldMapFrame.shown=true
local function add(k,x,y,dest,state) W.drivers[k]={key=k,name=k,heard=clock,dest=dest,price=500,state=state or "open",mapID=1446,x=x,y=y} end
local function tick(n) for i=1,n or 1 do for _,k in ipairs(WorldMapFrame.kids) do if k.scripts.OnUpdate then for j=1,10 do k.scripts.OnUpdate(k,0.1) end end end end end
local function draw() clock=clock+5 W.Map.Refresh() tick(1) end
local function marks() local r={} for _,k in ipairs(canvas.kids or {}) do if k.members and k.shown then r[#r+1]=k end end table.sort(r,function(a,b) return a.place<b.place end) return r end
local function says(text) local w=ns.status.label.text_ assert(w:find(text,1,true),"says '"..w.."', not '"..text.."'") end
-- nothing known
draw() says("Noch nicht gesucht") assert(#marks()==0)
begun=true tick() says("Suche Fahrer") begun=false look=clock-40 tick() says("Keine Fahrer gefunden  ·  zuletzt gesucht vor 40 s")
combat=true tick() says("keine Suche im Kampf") ns.status.scripts.OnClick(ns.status,"LeftButton") assert(pings==0,"asked in combat") combat=false
-- a click asks, once
ns.status.scripts.OnClick(ns.status,"LeftButton") ns.status.scripts.OnClick(ns.status,"LeftButton") assert(pings==1) says("Suche Fahrer")
clock=clock+31 answer={false,12} ns.status.scripts.OnClick(ns.status,"LeftButton") ns.status.scripts.OnClick(ns.status,"LeftButton") assert(pings==2)
clock=clock+13 answer={false,"offline"} ns.status.scripts.OnClick(ns.status,"LeftButton") assert(pings==3) says("Keine Fahrer gefunden")
-- drivers heard now
add("a",0.2,0.2,"Gadgetzan") add("b",0.2,0.2,"Gadgetzan") add("c",0.8,0.8,"Everlook") add("x",0.5,0.5,"Ratchet") add("p",0.5,0.8,"Ratchet","paused") add("gone",0.8,0.2,"Ratchet") add("hid",0.1,0.9,"Ratchet")
fire("DRIVERS") pass(2) draw() says("6 Fahrer  ·  letzte Meldung vor") assert(#marks()==0)
-- the list runs empty; one said that they close, one can't be reached
closed.x=clock away.gone=true W.drivers={} fire("DRIVERS") pass(2) clock=clock+600 draw()
local m=marks() assert(#m==2,"marks "..#m) assert(m[1].place=="Everlook" and #m[2].members==2) says("Stand: vor 10 min")
assert(not WuberMapGroupsOld.x and not WuberMapGroupsOld.p and WuberMapGroupsOld.a)
assert(m[1].tag.said=="10 min" and m[1].lvl<2016)
begun=true tick() says("suche neu") begun=false
m[2].scripts.OnEnter(m[2]) assert(W.tip[1]==m[2] and #W.tip[3]==4 and W.tip[3][1][1]:find("500c",1,true)) m[2].scripts.OnClick(m[2],"LeftButton") assert(log[#log]=="book:Gadgetzan") m[2].scripts.OnLeave(m[2])
-- a driver heard again: the marker there goes, the other stays
add("a",0.2,0.2,"Gadgetzan") fire("DRIVERS") pass(2) draw() m=marks() assert(#m==1 and m[1].place=="Everlook") says("1 Fahrer")
-- a restart of the client: GetTime starts anew, the ages stay
W.drivers={} local was=clock wall=wall+clock-50 clock=50 look=-1000 closed={} WorldMapFrame:Hide() WorldMapFrame:Show() draw() assert(#marks()==2,"after a restart "..#marks())
-- options
ns.opt.old=false ns.Changed() assert(#marks()==0) ns.opt.old=true ns.Changed() assert(#marks()==2)
ns.opt.status=false ns.Changed() assert(not ns.status.shown) ns.opt.status=true ns.Changed() assert(ns.status.shown)
-- "Wuber only": over everything, and back
W.db.mapOnly=true draw() assert(ns.status.lvl>2260 and #marks()==0) W.db.mapOnly=nil draw() assert(#marks()==2 and ns.status.lvl==sc.lvl+600)
-- pins off: nothing is shown
W.Map.SetShown(false) assert(#marks()==0 and not ns.status.shown) W.Map.SetShown(true) assert(#marks()==2 and ns.status.shown)
-- ten minutes in the channel, or half an hour in all: whoever is still not heard is gone
online=true tick() clock=clock+599 tick(11) assert(#marks()==2) clock=clock+2 tick(11) assert(#marks()==0)
online=false tick(11) assert(#marks()==2) clock=clock+1800 tick(11) assert(#marks()==0) fire("DRIVERS") pass(2) assert(next(WuberMapGroupsOld)==nil)
-- the tooltip says how Wuber is connected; a refused channel of somebody else is none of its business
local function tip() ns.status.scripts.OnEnter(ns.status) return W.tip[3][2][1] end
local function notice(kind,name) notices.scripts.OnEvent(notices,"CHAT_MSG_CHANNEL_NOTICE",kind,"","","1. "..name,"","",0,1,name) end
assert(tip():find("Noch nicht live",1,true)) notice("NOT_ALLOWED_IN_CHANNEL","Handel") notice("YOU_CHANGED","WuberRideA") assert(tip():find("Noch nicht live",1,true))
notice("NOT_ALLOWED_IN_CHANNEL","WuberRideA") assert(tip():find("Spielserver",1,true)) online=true assert(tip():find("Live verbunden",1,true))
online=false assert(tip():find("Spielserver",1,true)) clock=clock+1801 assert(tip():find("Noch nicht live",1,true))
