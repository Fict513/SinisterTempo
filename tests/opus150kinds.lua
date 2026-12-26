local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder coast")
ns.JourneyXP(200,24)
assert(ns.LabelJourney("quest"))
w.time=w.time+180
w.command("pathfinder ridge")
ns.JourneyXP(300,24) ns.LabelJourney("grind")
w.time=w.time+180
local a=ns.FieldReview()
assert(a.quest==4000 and a.grind==6000 and a.best.name=="ridge")
assert(not ns.LabelJourney("bad"))
w.clean() print("Opus kinds passed.")
