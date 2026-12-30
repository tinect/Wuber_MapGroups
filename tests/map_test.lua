-- Groups, list, prices, clicks, levels and the hide button (after stub.lua).
local said={}
if OLDV then
  local real,refresh=print,W.Map.Refresh print=function(s) said[#said+1]=s end
  own("Speed") own("Wuber_MapGroups") print=real
  assert(#said==1 and said[1]:find("3.0.0",1,true) and said[1]:find(OLDV,1,true),"no word about the old version")
  assert(W.Map.Refresh==refresh,"Wuber was changed all the same")
  return
end
own("Speed")
own("Wuber_MapGroups")
local function add(k,x,y,dest,price,state) W.drivers[k]={key=k,name=k,heard=clock-10,dest=dest,price=price,state=state or "open",mapID=1446,x=x,y=y} end
for i=1,19 do add("gad"..i,0.5+i*0.001,0.3+(i%4)*0.001,i==3 and "Tanaris" or "Gadgetzan",(20-i)*1000,i>17 and "busy" or "open") end
add("solo",0.1,0.9,"Steamwheedle",500)
for i=1,8 do W.drivers["told"..i]={key="told"..i,name="told"..i,dest="Everlook",price=900,state="open",told=true} end
W.ExactPlace=function(n) return n=="Everlook" and {name=n,mapID=1446,x=0.8,y=0.7} or {name=n} end
W.MyRow=true W.DriverBeacon=function() return {mapID=1446,x=0.5,y=0.3,state="open",price=5,dest="Gadgetzan"} end W.Me=function() return "me" end
WorldMapFrame.shown=true
W.Map.Refresh()
local function layer() for _,k in ipairs(sc.kids) do if k.clips then return k end end end
local function groups() local r={} for _,c in ipairs({canvas,layer()}) do for _,k in ipairs(c.kids or {}) do if k.drivers and k.shown then r[#r+1]=k end end end return r end
local function price(p) for _,k in ipairs(p.kids) do if k.said and k~=p.tag and k.shown then return k end end end
local function pinsUp() local n,p=0 for _,q in ipairs(mods["UI.Map.Base"].pins) do if q.shown and q.key then n=n+1 p=q end end return n,p end
local g=groups() assert(#g==2,"groups "..#g) if #g[1].drivers==8 then g[1],g[2]=g[2],g[1] end
assert(#g[1].drivers==19 and #g[2].drivers==8 and g[2].title=="Everlook") local n,p=pinsUp() assert(n==2,"pins "..n)
for _,q in ipairs(mods["UI.Map.Base"].pins) do if q.key=="solo" then p=q elseif q.shown then assert(q.key=="me") end end
assert(p.auraRing.up and p.portal)
local pr=price(p) assert(pr,"no price under the single pin") print("single price",pr.said,pr.lvl,p.level)
for _,q in ipairs(mods["UI.Map.Base"].pins) do if q.key=="me" then assert(not price(q)) end end
assert(pr.lvl==p.level+6)
print("grouped 19 ->", g[1].count.text_, g[1].tag.said, g[1].title, "group level", g[1].level, "single", p.level)
assert(g[1].tag.lvl<2016+4 and p.level+6<2016+4)
g[1].scripts.OnEnter(g[1]) assert(mods["UI.Map.Pins"].MouseOn()==g[1]) for _,l in ipairs(W.tip[3]) do print("  tip",l[1]) end
g[1].scripts.OnClick(g[1],"LeftButton")
local list for _,k in ipairs(WorldMapFrame.kids) do if k.rows then list=k end end
assert(list.shown) print("list",list.title.text_,list.rows[1].name.text_,list.rows[1].price.text_,list.more.text_)
assert(list.rows[1].key=="gad17")
W.tip=nil g[1].over=true clock=clock+5 W.Map.Refresh() for _,k in ipairs(WorldMapFrame.kids) do if k.scripts.OnUpdate then for i=1,12 do k.scripts.OnUpdate(k,1) end end end
assert(W.tip==nil or W.tip[1]~=g[1],"tip stays away")
list.scripts.OnMouseWheel(list,-1) list.scripts.OnMouseWheel(list,-1) list.scripts.OnMouseWheel(list,-1) print("scrolled",list.more.text_,list.rows[12].name.text_)
W.drivers.gad17=nil clock=clock+5 W.Map.Refresh() assert(list.shown and #list.group.drivers==18)
list.scripts.OnMouseWheel(list,9) list.rows[1].scripts.OnEnter(list.rows[1]) list.rows[1].scripts.OnClick(list.rows[1],"LeftButton") assert(not list.shown) assert(log[#log]=="confirm:gad16",log[#log])
g[1].scripts.OnClick(g[1],"RightButton") assert(log[#log]=="book:Gadgetzan",log[#log])
p.scripts.OnClick(p,"RightButton") assert(log[#log]=="book:Steamwheedle") p.scripts.OnClick(p,"LeftButton") assert(log[#log]=="confirm:solo")
g[1].scripts.OnLeave(g[1]) assert(mods["UI.Map.Pins"].MouseOn()==nil and tipOwner~=g[1])
g[1].scripts.OnEnter(g[1]) g[1]:Hide() assert(mods["UI.Map.Pins"].MouseOn()==nil) g[1]:Show()
g[1].scripts.OnClick(g[1],"LeftButton") local r1=list.rows[1] r1.scripts.OnEnter(r1) local n0=#log W.drivers[r1.key]=nil clock=clock+5 W.Map.Refresh()
r1.scripts.OnClick(r1,"LeftButton") assert(#log==n0 and list.shown,"unread row") clock=clock+1 r1.scripts.OnClick(r1,"LeftButton") assert(#log==n0+1 and not list.shown)
sc.w,sc.h=600,400 clock=clock+5 W.Map.Refresh() print("small map scale",groups()[1].scale,p.scale) assert(math.abs(groups()[1].scale-0.85)<1e-6) sc.w,sc.h=1000,700 clock=clock+5 W.Map.Refresh() assert(groups()[1].scale==1)

g[1].scripts.OnClick(g[1],"LeftButton") assert(list.shown) WorldMapFrame:Hide() assert(not list.shown) WorldMapFrame:Show()
-- zoom in
canvas.scale=40 for _,k in ipairs(WorldMapFrame.kids) do if k.scripts.OnUpdate then k.scripts.OnUpdate(k,1) end end
print("zoomed: groups",#groups(),"pins",(pinsUp()))
canvas.scale=1 for _,k in ipairs(WorldMapFrame.kids) do if k.scripts.OnUpdate then k.scripts.OnUpdate(k,1) end end
assert(#groups()==2 and pinsUp()==2)
-- stitched levels
OpenMapAPI={major=1,version=5,IsStitched=function() return true end,ArtTopLevel=function() return 2090 end,WorldFromMap=function(_,x,y) return x,y end,MapFromWorld=function(_,x,y) return x,y end}
clock=clock+5 W.Map.Refresh() _,p=pinsUp() print("stitched group",groups()[1].level,"single",p.level) assert(groups()[1].tag.lvl<2126 and p.level>=2090)
W.db.mapOnly=true clock=clock+5 W.Map.Refresh() _,p=pinsUp() print("wuber only single",p.level,"group",groups()[1].level)
local L=layer() assert(L and L.lvl==2200 and L.scale==canvas.scale)
for _,k in ipairs({p,groups()[1],groups()[2]}) do assert(k.parent==L and k.lvl>2200 and k.lvl<2260 and k:GetFrameLevel()==k.level) end
local solo for _,q in ipairs(mods["UI.Map.Base"].pins) do if q.key=="solo" then solo=q elseif q.key=="me" then assert(not price(q)) end end
assert(solo.parent==L and price(solo).lvl==solo.level+6 and groups()[1].tag.lvl<2260)
local old=canvas.scale canvas:SetScale(2.5) assert(L.scale==2.5) canvas:SetScale(old) canvas:SetAlpha(0) assert(L.alpha==0) canvas:SetAlpha(1)
local pill=W.Map.OnlyPill()
W.Map.UpdateHover() for _,k in ipairs(WorldMapFrame.kids) do if k.scripts.OnUpdate then k.scripts.OnUpdate(k,1) end end
local lv=pill:GetFrameLevel() assert(lv>2260,"pill "..tostring(lv))
W.db.mapOnly=nil clock=clock+5 W.Map.Refresh() local back=sc:GetFrameLevel()+600
assert(pill:GetFrameLevel()==back,"pill back")
for _,g in ipairs(groups()) do assert(g.parent==canvas and g.lvl<2126 and g.lvl==g.level) end
for _,q in ipairs(mods["UI.Map.Base"].pins) do assert(not q.shown or (q.parent==canvas and q.lvl==q.level and q.level<2200)) end
for i=1,3 do W.db.mapOnly=true clock=clock+5 W.Map.Refresh() W.db.mapOnly=nil clock=clock+5 W.Map.Refresh() end
assert(#groups()==2 and pinsUp()==2)
-- Wuber 3.0.2: pins that lie on each other share one card and one click, by where they are on the screen
do
  local key,dest=solo.key,W.drivers[solo.key].dest
  local function middle(f,x) f.GetCenter=function(self) return x/self:GetEffectiveScale(),300/self:GetEffectiveScale() end end
  middle(solo,300)
  -- the list lies over the pin of a driver to the same place: a row's card is about its own driver only
  local mine
  for _,k in ipairs(groups()) do for _,d in ipairs(k.drivers) do if d.key~=key then mine=mine or {k,d} end end end
  mine[1].scripts.OnClick(mine[1],"LeftButton") assert(list.shown)
  local row for _,r in ipairs(list.rows) do if r.shown and not row then row=r end end
  local rd=W.drivers[row.key] local was=rd.dest rd.dest=dest
  middle(row,300) row.scripts.OnEnter(row)
  assert(W.tip[1]==row and W.tip[2]~="To "..dest,"a row's card shows the pins under the list") assert(not row.crowd)
  row.scripts.OnLeave(row) rd.dest=was list:Hide()
  -- a pin beside a grouped one: Wuber fills its card while all pins are shown; the grouped one is in the group's list, not in this card
  local other for _,p in ipairs(mods["UI.Map.Base"].pins) do if p.key==mine[2].key then other=p end end
  local od=W.drivers[other.key] was=od.dest od.dest=dest middle(other,302)
  solo.scripts.OnEnter(solo) assert(not solo.crowd) clock=clock+5 W.Map.Refresh()
  assert(solo.shown and not other.shown) assert(not solo.crowd,"a grouped driver in a single pin's card")
  solo.scripts.OnLeave(solo) od.dest=was
  for _,f in ipairs{solo,row,other} do f.GetCenter=nil end clock=clock+5 W.Map.Refresh()
end
-- price tags: cut for the scale they have in the end, also when Wuber scales its pins later
local function cutRight() for _,f in ipairs({solo,table.unpack(groups())}) do for _,k in ipairs({f.tag or false,price(f) or false}) do
  if k and k.shown then assert(math.abs(k.wuberShapes[1].scale/k:GetEffectiveScale()-1)<0.011,"corners cut for another scale") end end end end
local function tick() for _,k in ipairs(WorldMapFrame.kids) do if k.scripts.OnUpdate then k.scripts.OnUpdate(k,1) end end end
cutRight()
local was=canvas.scale canvas:SetScale(0.02) for _,f in ipairs(groups()) do f.tag:Hide() f.tag:Show() end price(solo).wuberShapes[1]:Fit()
canvas:SetScale(was) tick() cutRight()
canvas:SetScale(was*3) tick() tick() cutRight() canvas:SetScale(was) tick() tick() cutRight()
-- toggle
local t for _,k in ipairs(sc.kids) do if k.label and k.label.text_=="Wuber ausblenden" then t=k end end
t.scripts.OnClick(t,"LeftButton") assert(W.db.mapPins==false and #groups()==0 and pinsUp()==0 and t.shown) print(t.label.text_)
t.scripts.OnClick(t,"LeftButton") assert(#groups()==2 and t.label.text_=="Wuber ausblenden")
local t0=os.clock() for i=1,50 do clock=clock+5 W.Map.Refresh() end
