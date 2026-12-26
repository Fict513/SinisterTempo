local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
s.interruptible=false s.extraRisk=true ns.apex.ttd=2 ns.apex.untilTime=11
ns.RaidPlan(s,10)
assert(s.holdBurst and m.encounter.life==2 and s.raidCue:match("defense"))
s.holdBurst=nil ns.RaidPlan(s,12)
assert(not s.holdBurst and not s.raidCue)
w.clean() print("Opus pressure passed.")
