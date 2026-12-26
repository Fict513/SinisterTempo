local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
s.castPriority="danger"
ns.RaidPlan(s,10)
assert(m.encounter.rank==4 and m.encounter.kind=="Dungeon")
s.castPriority="heal"
ns.RaidPlan(s,10)
assert(m.encounter.rank==3 and s.raidCue:match("heal"))
w.clean() print("Opus priority passed.")
