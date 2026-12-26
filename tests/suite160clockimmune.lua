local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true},model={tickDelay=.2,tickPeriod=2,tickGain=20,speed=2.2,offSpeed=1.3},swingDelay=.25,offDelay=.6,energy=90,maximum=100,networkDelay=.3,cp=2,melee=true}
ns.ResponseBudget=function() return .2 end
local d=ns.monitor
assert(ns.MissedAttack("target","IMMUNE") and not ns.MissedAttack("player","IMMUNE"))
ns.JointClock(s) assert(d.joint)
ns.Disruption("IMMUNE",5)
ns.PrecisionWindow(s,5.1)
assert(s.recheck=="IMMUNE" and s.tickUncertain and not d.joint and not s.swingDelay and not s.offDelay)
assert(s.planExpiry==5.45 and not s.capRisk)
ns.PrecisionWindow(s,5.5) assert(not d.disruption)
w.clean() print("Cadence clockimmune passed.")
