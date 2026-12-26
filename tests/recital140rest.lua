local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder north")
ns.apex.pending={rest=w.time+10,restEnd=w.time+23}
w.time=w.time+200
ns.JourneyXP(300,24)
local a=ns.JourneyRows()[1]
assert(a.rest==13 and a.other==187 and a.ready and a.rate==5400)
w.command("pathfinder off")
w.time=w.time+50
assert(ns.JourneyRows()[1].seconds==200)
w.clean() print("Recital rest passed.")
