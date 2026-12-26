local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder coast")
ns.JourneyXP(1000,24)
ns.XPProgress=function() return 600,1000,24 end
local r=ns.journey.active
local function batch(n,lv,xp,t,rest)
    for j=1,n do ns.JourneyPair({mobLevel=lv,level=24,route="coast",dt=7,xp=xp},t,rest) end
end
w.time=w.time+180
r.rest,r.rests,r.kills,r.combat=40,4,5,80
ns.ApexHealth=function() return .85 end
batch(5,24,50,15,5)
local f=ns.Expedition() assert(f.restShare==.5 and f.immediate==18000 and f.afterRest==9000)
w.clean() print("Cadence routerest passed.")
