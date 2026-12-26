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
batch(7,24,50,10,1) batch(6,25,42,10,0) batch(5,22,10,10,0)
local f=ns.Expedition()
assert(#f.gaps==2 and f.gaps[1].level==22 and f.gaps[2].level==25)
w.clean() print("Cadence routebands passed.")
