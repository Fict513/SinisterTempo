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
r.rest,r.rests,r.kills,r.combat=60,3,8,90 ns.ApexHealth=function() return .9 end
batch(10,24,50,15,nil) batch(4,24,70,14,4)
assert(not ns.Expedition().rest)
batch(1,24,70,14,4) assert(ns.Expedition().pullXP==70)
w.clean() print("Cadence routelegacy passed.")
