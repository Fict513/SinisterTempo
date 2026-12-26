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
batch(5,24,60,10,1)
assert(ns.Expedition().recent)
w.command("pathfinder ridge") assert(not ns.Expedition().recent)
w.combat=true assert(not ns.Expedition())
w.clean() print("Cadence routeseparate passed.")
