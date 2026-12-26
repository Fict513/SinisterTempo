local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true},model={tickDelay=.2,tickPeriod=2,tickGain=20,speed=2.2,offSpeed=1.3},swingDelay=.25,offDelay=.6,energy=90,maximum=100,networkDelay=.3,cp=2,melee=true}
ns.ResponseBudget=function() return .2 end
local d=ns.monitor
ns.Disruption("DODGE",2) ns.PrecisionWindow(s,2.01) assert(d.window)
ns.MeterEvent("PLAYER_TARGET_CHANGED",2.1)
assert(not d.window and not d.disruption and not d.joint)
w.clean() print("Cadence swap passed.")
