local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
for j=1,35 do m.db.route="a"..j ns.JourneySelect() end
assert(#ns.journey.list==32 and ns.journey.list[1].name=="a4")
ns.db.journey.rows[1].xp=-1
ns.db.journey.rows[2].name="|H"
ns.InitJourney(false)
assert(#ns.JourneyRows()==30)
w.env.UnitLevel=function() return w.secret end
ns.JourneySelect() assert(not ns.journey.active)
w.clean() print("Recital limits passed.")
