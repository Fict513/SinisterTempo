local w,ns,m=dofile("tests/maestro130client.lua")()
local s={melee=true,valid=true,known={strike=1},ready={strike=true},usable={strike=true},cost={strike=45},energy=45,config={adaptive=true,margin=.3}}
ns.MeterReview(s,"strike","BUILD",nil,0)
local d,t,g,n=ns.MeterStatus()
assert(#g==12 and g[4] and not g[5] and n>=1)
ns.ClearMonitor()
assert(ns.monitor.price==0)
w.clean() print("Opus checklist passed.")
