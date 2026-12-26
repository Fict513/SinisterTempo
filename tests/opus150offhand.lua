local w,ns,m=dofile("tests/maestro130client.lua")()
local s={melee=true,config={adaptive=true},model={speed=2,offSpeed=1.5,mainSwingLow=40,offSwingLow=15,calibration=.8,tickDelay=.5},swingDelay=.5,offDelay=.4,lifetime=1,targetHP=40}
for i=1,3 do ns.OffClock(.25) end
ns.JointClock(s)
assert(not s.offDelay and not s.jointClose and ns.monitor.joint.low==32)
w.clean() print("Opus offhand passed.")
