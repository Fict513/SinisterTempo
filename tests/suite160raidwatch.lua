local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true,survival=true,kickPredict=true},environment="party",low={},ready={kick=true,blade=true},
usable={kick=true,blade=true},castEnd=12,healing=true,interruptible=true,maximum=100,groupCast=true}
ns.ResponseBudget=function() return .46 end
ns.RaidPlan(s,10) ns.MeterEvent("PLAYER_REGEN_ENABLED",13)
assert(m.encounter.window.slack>0)
ns.MeterEvent("PLAYER_TARGET_CHANGED",14) assert(not m.encounter)
w.clean() print("Cadence raidwatch passed.")
