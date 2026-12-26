local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},
usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
ns.ResponseBudget=function() return .46 end
s.low.kick=true s.usable.kick=false s.kickDelay=1.6 s.kickCost=25
ns.RaidPlan(s,10) assert(s.askKick and not s.poolCost and s.interruptWindow.slack<0)
w.clean() print("Cadence raidtight passed.")
