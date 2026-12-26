local w,ns,m=dofile("tests/maestro130client.lua")()
ns.VirtuosoFight({elapsed=8,verdict={predicted=7,actual=8,segment=2},rows={{at=1,key="strike",segment=1},{at=4,key="evis",segment=2}}})
local r=ns.CheckForecasts() assert(r.count==0 and r.skipped==1 and not r.mae)
w.clean() print("Cadence auditswap passed.")
