local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder coast")
ns.JourneyXP(200,24)
for _,mob in ipairs({22,23,24}) do
    for i=1,5 do ns.JourneyPair({mobLevel=mob,level=24,route="coast",xp=mob==22 and 10 or 100},10) end
end
local a=ns.FieldReview().route
assert(a.low==23 and a.high==24)
w.clean() print("Opus band passed.")
