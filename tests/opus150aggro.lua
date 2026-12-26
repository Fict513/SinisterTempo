local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
s.interruptible=false s.environment="raid" s.threatWarning=true
ns.RaidPlan(s,10)
assert(s.holdBurst and not s.ready.blade and s.raidCue:match("aggro") and m.encounter.kind=="Raid")
w.clean() print("Opus aggro passed.")
