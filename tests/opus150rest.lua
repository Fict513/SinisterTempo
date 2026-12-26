local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder coast")
ns.JourneyXP(200,24)
local r=ns.journey.active
r.combat=120 r.rest=60 r.rests=3 r.kills=5 r.bands[0]={n=5,dt=100,xp=500}
ns.ApexHealth=function() return .8 end
local a=ns.FieldReview()
assert(a.rest==20 and a.pullXP==100 and a.immediate==18000 and a.afterRest==9000)
r.deaths=1
assert(not ns.FieldReview().rest)
w.clean() print("Opus rest passed.")
