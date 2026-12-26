local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},
usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
ns.ResponseBudget=function() return .46 end
ns.RaidPlan(s,10)
local t=s.interruptWindow assert(t.deadline==11.54 and t.slack==1.54 and t.available and not s.askKick)
assert(m.encounter.window==t)
w.clean() print("Cadence raidslack passed.")
