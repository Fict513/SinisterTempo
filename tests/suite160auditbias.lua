local w,ns,m=dofile("tests/maestro130client.lua")()
for _,p in ipairs({11,8,13,10}) do
    ns.VirtuosoFight({elapsed=10,verdict={predicted=p,actual=10,segment=1},rows={{at=1,key="strike",segment=1}}})
end
local r=ns.CheckForecasts() assert(r.mae==1.5 and r.bias==.5 and r.within==2 and r.p90==3 and r.count==4)
w.clean() print("Cadence auditbias passed.")
