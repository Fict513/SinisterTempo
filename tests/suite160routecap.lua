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
batch(20,24,9,10,2) batch(20,24,15,10,2) batch(20,24,20,10,2)
local f=ns.Expedition() assert(f.recent.n==20 and f.recent.rate==7200 and f.prior.rate==5400)
w.clean() print("Cadence routecap passed.")
