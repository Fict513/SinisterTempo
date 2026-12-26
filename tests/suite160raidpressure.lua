local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},
usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
ns.ResponseBudget=function() return .46 end
s.interruptible=false s.threatWarning=true s.extraRisk=true
ns.apex.untilTime,ns.apex.ttd=12,3
ns.RaidPlan(s,10) assert(s.holdBurst and not s.ready.blade and s.raidCue:find("tank"))
w.clean() print("Cadence raidpressure passed.")
