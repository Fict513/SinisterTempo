local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
s.castEnd=10.1
ns.RaidPlan(s,10)
assert(s.askKick and m.encounter.backup and s.raidCue:match("backup"))
ns.MeterEvent("PLAYER_EQUIPMENT_CHANGED",11)
assert(not m.encounter)
w.clean() print("Opus backup passed.")
