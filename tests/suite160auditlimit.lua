local w,ns,m=dofile("tests/maestro130client.lua")()
for j=1,104 do
    ns.VirtuosoFight({elapsed=5,verdict={predicted=j,actual=5,segment=1},rows={{at=0,key="strike",segment=1}}})
end
local r=ns.CheckForecasts() assert(r.count==100 and r.p90==89 and r.values[1]==0)
w.combat=true assert(not ns.CheckForecasts())
w.clean() print("Cadence auditlimit passed.")
