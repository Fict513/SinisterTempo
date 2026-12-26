local w,ns,m=dofile("tests/maestro130client.lua")()
local s={melee=true,config={adaptive=true},model={speed=2,offSpeed=1.5,mainSwingLow=40,offSwingLow=15,calibration=.8,tickDelay=.5},swingDelay=.5,offDelay=.4,lifetime=1,targetHP=40}
ns.JointClock(s)
assert(s.jointClose and ns.monitor.joint.low==44 and ns.monitor.clockPairs==1)
ns.MeterEvent("PLAYER_TARGET_CHANGED",5)
assert(not ns.monitor.joint)
w.clean() print("Opus joint passed.")
