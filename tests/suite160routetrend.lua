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
batch(5,24,30,10,2) batch(5,24,45,10,1)
local f=ns.Expedition() assert(f.change==50 and f.recent.rest==.1 and f.prior.rate==10800)
assert(f.paired==375 and f.unclassified==625)
w.clean() print("Cadence routetrend passed.")
