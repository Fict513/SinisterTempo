local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder coast")
ns.JourneyXP(200,24)
ns.XPProgress=function() return 600,1000,24 end
w.time=w.time+180
local a=ns.FieldReview()
assert(a.remaining==400 and a.eta==360 and ns.FieldText(a):match("06m"))
ns.XPProgress=function() return 600,1000,25 end
assert(not ns.FieldReview().eta)
w.clean() print("Opus eta passed.")
