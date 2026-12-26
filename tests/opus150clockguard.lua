local w,ns,m=dofile("tests/maestro130client.lua")()
local s={melee=true,config={adaptive=true},model={speed=2,offSpeed=1.5,mainSwingLow=40,offSwingLow=15,calibration=.8,tickDelay=.5},swingDelay=.5,offDelay=.4,lifetime=1,targetHP=40}
s.melee=false
ns.JointClock(s)
s.melee=true s.ccRisk=true
ns.JointClock(s)
assert(not ns.monitor.joint)
s.ccRisk=false s.offDelay=1.2
ns.JointClock(s)
assert(not s.jointClose)
w.clean() print("Opus clockguard passed.")
