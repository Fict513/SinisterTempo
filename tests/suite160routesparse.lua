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
batch(4,24,30,12,0)
assert(not ns.Expedition().recent)
batch(1,24,30,12,1) assert(ns.Expedition().recent.n==5 and not ns.Expedition().prior)
w.clean() print("Cadence routesparse passed.")
