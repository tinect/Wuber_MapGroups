-- What Cache.lua keeps over a /reload, a relog and a restart of the client. Started by run.js.
local clock,wall=5000,1000000
function GetTime() return clock end function time() return wall end
C_Timer={After=function(_,f) f() end}
local ev function CreateFrame() return {RegisterEvent=function() end,SetScript=function(_,_,f) ev=f end} end
local function boot(unreached,hidden)
  local mods={["Net.Base"]={fb={unreached=unreached or {}}},["Net.Beacons"]={}}
  Wuber={VERSION="3.0.0",drivers={},hiddenDrivers={}} local W=Wuber
  W.Mod=function(n) return mods[n] end W.Safe=function(_,f) assert(xpcall(f,function(e) print(debug.traceback(e)) end)) end
  W.HeardDriver=function(k) return W.drivers[k] end W.IsHidden=function(k) return hidden==k end
  W.DriversChanged=function() end mods["Net.Beacons"].list=function(k,d) W.drivers[k]=d end
  W.ExpireDrivers=function() for k,d in pairs(W.drivers) do if clock-d.heard>150 and (d.whisperAt==nil or clock-d.whisperAt>660) then W.drivers[k]=nil end end end
  assert(load(READ(ADDON.."/Cache.lua"),"@Cache"))() ev(nil,"PLAYER_LOGIN") return W end
local function names(W) local t={} for k in pairs(W.drivers) do t[#t+1]=k end table.sort(t) return table.concat(t,",") end
local W=boot()
local function fill(W) W.drivers={ w={key="w",heard=clock-600,whisperAt=clock-600,orderPrice=5,chanOn={}}, c={key="c",heard=clock-100}, old={key="old",heard=clock-140}, t={key="t",told=true,heard=clock}, h={key="h",heard=clock}, u={key="u",heard=clock} } end
fill(W) ev(nil,"PLAYER_LOGOUT") clock=clock+20 wall=wall+20
W=boot({u={}},"h") assert(names(W)=="c,w",names(W)) assert(W.drivers.w.heard==clock-620 and not W.drivers.w.orderPrice and not W.drivers.w.chanOn)
-- client restarted: GetTime starts anew
fill(W) W.drivers.w.whisperAt=clock-300 W.drivers.w.heard=clock-300 ev(nil,"PLAYER_LOGOUT") clock=50 wall=wall+200
W=boot() assert(names(W)=="w",names(W)) assert(clock-W.drivers.w.whisperAt==500)
fill(W) ev(nil,"PLAYER_LOGOUT") wall=wall+5000 W=boot() assert(names(W)=="")
