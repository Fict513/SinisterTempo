local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder coast")
ns.JourneyXP(200,24)
w.time=w.time+179
assert(not ns.FieldReview().rate)
w.time=w.time+1
local a=ns.FieldReview()
assert(a.rate==4000 and a.best.name=="coast" and a.share==100)
w.clean() print("Opus route passed.")
