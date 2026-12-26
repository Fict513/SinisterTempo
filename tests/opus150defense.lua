local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
s.defense="evasion" s.castEnd=10.1
ns.RaidPlan(s,10)
assert(s.askKick and not s.raidCue)
s.config.adaptive=false s.ccRisk=true
ns.RaidPlan(s,10)
assert(s.ready.blade)
w.clean() print("Opus defense passed.")
