local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},
usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
ns.ResponseBudget=function() return .46 end
s.interruptible=false ns.RaidPlan(s,10)
assert(not s.interruptWindow and not s.askKick)
s.interruptible=true ns.RaidPlan(s,12) assert(not s.interruptWindow)
w.clean() print("Cadence raidsilence passed.")
