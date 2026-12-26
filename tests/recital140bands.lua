local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder a")
local function add(lvl,xp,n)
    for j=1,n do ns.JourneyPair({level=24,route="a",mobLevel=lvl,xp=xp},10) end
end
add(24,100,5) add(23,94,5) add(22,85,5) add(25,180,4)
local a=ns.JourneyRows()[1]
assert(a.low==23 and a.high==24 and a.rateBand==36000)
add(25,180,1)
a=ns.JourneyRows()[1] assert(a.low==25 and a.high==25)
w.clean() print("Recital bands passed.")
