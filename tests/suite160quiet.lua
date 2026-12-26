local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true},model={tickDelay=.2,tickPeriod=2,tickGain=20,speed=2.2,offSpeed=1.3},swingDelay=.25,offDelay=.6,energy=90,maximum=100,networkDelay=.3,cp=2,melee=true}
ns.ResponseBudget=function() return .2 end
local d=ns.monitor
s.config.adaptive=false ns.PrecisionWindow(s,2) assert(not d.window)
s.config.adaptive=true s.model.tickDelay=nil s.offDelay=nil s.swingDelay=nil ns.PrecisionWindow(s,3)
assert(d.window.gain==0 and d.window.mh==0 and d.window.oh==0)
w.clean() print("Cadence quiet passed.")
