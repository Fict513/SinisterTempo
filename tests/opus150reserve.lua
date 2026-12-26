local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
s.low.kick=true s.usable.kick=false s.kickRemaining=.5 s.kickCost=25
ns.RaidPlan(s,10)
assert(s.poolCost==25 and s.planExpiry>10)
s.poolCost=nil s.kickRemaining=3
ns.RaidPlan(s,10)
assert(not s.poolCost and s.askKick)
w.clean() print("Opus reserve passed.")
