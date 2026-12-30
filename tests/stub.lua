-- A stand-in for the game's map and for the rest of Wuber, with Wuber's own map modules and this addon's options on it.
-- run.js puts it in front of map_test.lua and speed_test.lua.
unpack = table.unpack
math.pow = function(a,b) return a^b end
local clock = 100
function GetTime() return clock end
local timers = {}
C_Timer = { After = function(wait,fn) timers[#timers+1]={at=clock+wait,fn=fn} end }
local function pass(seconds) clock=clock+seconds for i=#timers,1,-1 do local t=timers[i] if t.at<=clock then table.remove(timers,i) t.fn() end end end
function GetLocale() return "deDE" end
function wipe(t) for k in pairs(t) do t[k]=nil end return t end
function hooksecurefunc(t,k,f) if type(t)~="table" then return end local o=t[k] rawset(t,k,function(...) o(...) f(...) end) end
local F = {}
local function obj(kind)
  local o = { kind=kind, shown=true, scripts={}, lvl=1, scale=1, w=100, h=20 }
  return setmetatable(o, { __index=function(t,k) if F[k] then return F[k] end
    if type(k)=="string" and k:match("^%u") then return function() end end end })
end
local function vis(o) return o.shown and (not o.parent or vis(o.parent)) end
function F:SetParent(p) if self.parent then for i,k in ipairs(self.parent.kids) do if k==self then table.remove(self.parent.kids,i) break end end self.lvl=p.lvl+1 end self.parent=p p.kids=p.kids or {} table.insert(p.kids,self) end
function F:SetAlpha(a) self.alpha=a end
function F:GetAlpha() return self.alpha or 1 end
function F:SetClipsChildren(b) self.clips=b end
function F:GetParent() return self.parent end
function F:IsShown() return self.shown end
function F:IsVisible() return vis(self) end
local function hid(o) if o.scripts.OnHide then o.scripts.OnHide(o) end for _,k in ipairs(o.kids or {}) do if k.shown then hid(k) end end end
function F:Hide() if self.shown then local v=vis(self) self.shown=false if v then hid(self) end end end
function F:Show() if not self.shown then self.shown=true if self.scripts.OnShow and vis(self) then self.scripts.OnShow(self) end end end
function F:SetShown(b) if b then self:Show() else self:Hide() end end
function F:SetScript(n,f) self.scripts[n]=f end
function F:GetScript(n) return self.scripts[n] end
function F:HookScript(n,f) local o=self.scripts[n] self.scripts[n]=function(...) if o then o(...) end f(...) end end
function F:SetFrameLevel(l) assert(l>=0 and l<=10000) self.lvl=l end
function F:GetFrameLevel() return self.lvl end
function F:SetScale(s) assert(s>0) self.scale=s end
function F:GetScale() return self.scale end
function F:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
function F:SetSize(w,h) self.w,self.h=w,h end
function F:SetWidth(w) self.w=w end
function F:SetHeight(h) self.h=h end
function F:GetWidth() return self.w end
function F:GetHeight() return self.h end
function F:SetPoint(...) self.point={...} end
function F:SetText(t) self.text_=t end
function F:GetText() return self.text_ end
function F:GetStringWidth() return #(self.text_ or "")*6 end
function F:SetTexture() return true end
function F:IsMouseOver() return self.mouse==true end
local function child(self) local o=obj("r") F.SetParent(o,self) return o end
F.CreateTexture,F.CreateFontString,F.CreateAnimationGroup,F.CreateAnimation=child,child,child,child
function CreateFrame(k,n,p) local o=obj(k) if p then o:SetParent(p) end return o end
UIParent=CreateFrame("Frame")
WorldMapFrame=CreateFrame("Frame") WorldMapFrame.shown=false
local sc=CreateFrame("Frame",nil,WorldMapFrame) sc.lvl=2000 WorldMapFrame.ScrollContainer=sc
local canvas=CreateFrame("Frame",nil,sc) canvas.lvl=2001 canvas.w,canvas.h=1000,700 sc.Child=canvas
function WorldMapFrame:GetMapID() return 1446 end
local LV={PIN_FRAME_LEVEL_MAP_EXPLORATION=2002,PIN_FRAME_LEVEL_OPENMAP_ICONS=2120,PIN_FRAME_LEVEL_ACTIVE_QUEST=2140,PIN_FRAME_LEVEL_TOPMOST=2190}
function WorldMapFrame:GetPinFrameLevelsManager() return { GetValidFrameLevel=function(_,k) return LV[k] end } end
Questie={}
-- W
local log={}
local mods={}
W={ VERSION=OLDV or "3.0.0", db={}, drivers={}, myKey="me", L=setmetatable({}, {__index=function(_,k) return k end}), ride={}, net={} }
Wuber=W
function W.Module(n) mods[n]=mods[n] or {} return mods[n] end
W.Mod=W.Module
function W.Safe(w,f,...) local r={xpcall(f,debug.traceback,...)} if not r[1] then print("ERROR",w,r[2]) os.exit(1) end return table.unpack(r) end
function W.Num(v) return type(v)=="number" and v or nil end
function W.Str(v) return type(v)=="string" and v or nil end
function W.Plain(v) return v end
function W.PlaceLabel(p) return p end
function W.ShowName(n) return n end
function W.ShowService(n) return n end
function W.Money(c) return c.."c" end
function W.Lf(f,...) return f:format(...) end
function W.Plural(n,a,b) return a:format(n) end
function W.LC(_,b) return b end
function W.GamepadUI() return false end
local heard={} function W.Listen(n,f) heard[n]=heard[n] or {} table.insert(heard[n],f) end local function fire(n) for _,f in ipairs(heard[n] or {}) do f() end end function W.On() end function W.OnLogin() end function W.After() end function W.Fire() end
function W.Now() return clock end function W.Sound() end
function W.SamePlace(a,b) return a==b end function W.GoesTo() return false end function W.ExactPlace(n) return {name=n} end
function W.LowerFare(a,b) return not b or a.price<b.price end
function W.DriverBeacon() return nil end function W.GuildRideWith() return false end
function W.DriversSorted() local l={} for _,d in pairs(W.drivers) do l[#l+1]=d end return l end
W.PLACES={} W.INSTANCE_PLACE={} function W.InCombat() return false end function W.VigGold() return false end
W.UI={Show=function(a,b) log[#log+1]=a..":"..tostring(b) return true end,Picked=function() end,Toast=function() end,
 Act=function(m,n,a) return m.Acts[n](a) end,
 ItemAt=function(l,i,id) for j=i,#l do if l[j].id==id then l[i],l[j]=l[j],l[i] return l[i] end end table.insert(l,i,{id=id}) return l[i] end,
 CutAfter=function(l,n) for i=#l,n+1,-1 do l[i]=nil end return l end}
local tipOwner
local TH={C={},SetIcon=function() end,SetFont=function() end,TipShow=function(o,t,l) W.tip={o,t,l} tipOwner=o end,TipHide=function(o) if o==nil or o==tipOwner then tipOwner=nil end end,
 TipOwner=function() return tipOwner end,RGB=function() return .5,.4,.9,1 end,Look=function() return {1,.8,.2,1} end,HasArt=function() return true end,MayMove=function() return "full" end,
 Code=function() return "" end,Changed=function() return true end,OnTheme=function() end,FitWidth=function(_,w) return #w*6 end,PixelScale=function(f) return f:GetEffectiveScale() end,
 -- (as Wuber: corners are cut for the scale of the moment, and again when the frame is shown, not when it is scaled)
 Surface=function(f) local s={Fit=function(s) s.scale=f:GetEffectiveScale() end} s:Fit() f.wuberShapes={s} f:SetScript("OnShow",function() s:Fit() end) return {edge={Even=function() end},SetKind=function() end} end,
 Animate={SpinSet=function() return {Add=function() end,Remove=function() end} end}}
TH.Text=function(p) return p:CreateFontString() end TH.Icon=function(p) return p:CreateTexture() end
TH.Pill=function(p,w,st,wd,h) local b=CreateFrame("Button",nil,p) b:SetSize(wd,h) b.label=b:CreateFontString() b.label:SetText(w) b.SetLabel=function(s,x) s.label:SetText(x) end b.SetStyle=function() end b.SetSign=function() end return b end
W.Theme=TH W.FX={Portal=function(p) local f=CreateFrame("Frame",nil,p) f.Set=function() end f.Stop=function() f.still=true end f.Play=function() f.still=false end return f end}
local function load_(path,name) assert(load(READ(path),"@"..name))("x",W) end
for _,f in ipairs{"Base","Pins","Route","Map"} do load_(WUBER.."/UI/Map/"..f..".lua",f) end
local ns={}
local function own(name) assert(load(READ(ADDON.."/"..name..".lua"),"@"..name))("Wuber_MapGroups",ns) end
local make=CreateFrame CreateFrame=function(...) local f=make(...) ns.loader=f return f end
own("Options") CreateFrame=make
function ns.Load(name) ns.loader.scripts.OnEvent(ns.loader,"ADDON_LOADED",name) end
