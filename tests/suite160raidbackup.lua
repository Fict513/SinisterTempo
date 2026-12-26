local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},
usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
ns.ResponseBudget=function() return .46 end
s.kickCooldown=true s.ready.kick=false
ns.RaidPlan(s,10) assert(s.askKick and not s.interruptWindow.slack and not s.poolCost)
w.clean() print("Cadence raidbackup passed.")
