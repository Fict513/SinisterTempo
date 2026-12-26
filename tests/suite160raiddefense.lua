local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},
usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
ns.ResponseBudget=function() return .46 end
s.defense=true s.castEnd=10.2 ns.RaidPlan(s,10)
assert(s.askKick and not s.raidCue and ns.ApexLabel(s)~="Kick now")
w.clean() print("Cadence raiddefense passed.")
