local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder x")
ns.JourneyXP(101,24)
ns.JourneyEvent("PLAYER_LOGOUT")
w.time=w.time+5000
ns.InitJourney(false) ns.JourneySelect()
local a=ns.JourneyRows()[1]
assert(a.xp==101 and a.visits==2 and a.seconds==0)
w.command("pathfinder clear")
assert(#ns.JourneyRows()==0 and not ns.journey.active)
w.clean() print("Recital visits passed.")
