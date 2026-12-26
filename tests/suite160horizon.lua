local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true},model={tickDelay=.2,tickPeriod=2,tickGain=20,speed=2.2,offSpeed=1.3},swingDelay=.25,offDelay=.6,energy=90,maximum=100,networkDelay=.3,cp=2,melee=true}
ns.ResponseBudget=function() return .2 end
local d=ns.monitor
ns.PrecisionWindow(s,1)
local x=d.window assert(x.horizon==.3 and x.mh==1 and x.oh==0 and x.gain==20 and x.cap==10)
assert(s.capRisk==10 and ns.ContextCue(s):match("10"))
w.clean() print("Cadence horizon passed.")
