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
batch(6,24,30,10,2) batch(6,24,60,10,1)
local f=ns.Expedition()
assert(f.fast<f.eta and f.eta<f.slow and f.slow==400/3)
ns.XPProgress=function() return 2,100,25 end assert(not ns.Expedition().fast)
w.clean() print("Cadence routerange passed.")
