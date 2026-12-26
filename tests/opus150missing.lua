local w,ns,m=dofile("tests/maestro130client.lua")()
local s={melee=true,valid=true,known={strike=1},ready={strike=true},usable={strike=true},cost={strike=45},energy=45,config={adaptive=true,margin=.3}}
s.energy=0 s.cost=nil
assert(ns.MeterReview(s,"strike","BUILD",nil,10)=="strike" and ns.monitor.missing==1)
s.stealth=true
ns.MeterReview(s,"strike","BUILD",nil,11)
assert(ns.monitor.checked==1)
w.clean() print("Opus missing passed.")
