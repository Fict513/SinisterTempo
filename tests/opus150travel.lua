local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder coast")
ns.JourneyXP(200,24)
ns.JourneyEvent("PLAYER_STARTED_MOVING")
w.time=w.time+170 ns.JourneyEvent("PLAYER_STOPPED_MOVING")
w.time=w.time+30
local a=ns.FieldReview()
assert(a.loss=="travel" and a.share==85)
w.clean() print("Opus travel passed.")
