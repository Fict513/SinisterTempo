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
assert(ns.LabelJourney("quest"))
w.command("pathfinder ridge") ns.LabelJourney("grind") ns.JourneyXP(500,24)
w.time=w.time+180
local f=ns.Expedition() assert(f.questLead==100 and f.quest==20000 and f.grind==10000)
w.clean() print("Cadence routelabel passed.")
