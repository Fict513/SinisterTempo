local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
s.interruptible=false s.ccRisk=true s.crowded=true
ns.RaidPlan(s,10)
assert(not s.ready.blade and not s.usable.blade and m.encounter.protect)
assert(s.raidCue:match("hold cleave"))
w.clean() print("Opus control passed.")
