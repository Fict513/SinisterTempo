local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true},model={tickDelay=.2,tickPeriod=2,tickGain=20,speed=2.2,offSpeed=1.3},swingDelay=.25,offDelay=.6,energy=90,maximum=100,networkDelay=.3,cp=2,melee=true}
ns.ResponseBudget=function() return .2 end
local d=ns.monitor
ns.ResponseBudget=function() return .6 end
ns.PrecisionWindow(s,1)
assert(d.window.horizon==.6 and d.window.oh==1 and d.window.mh==1)
s.networkDelay=.51 ns.PrecisionWindow(s,2) assert(d.window.uncertain and not d.window.cap)
w.clean() print("Cadence response passed.")
