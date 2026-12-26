local w,ns,m=dofile("tests/maestro130client.lua")()
local s={melee=true,valid=true,known={strike=1},ready={strike=true},usable={strike=true},cost={strike=45},energy=45,config={adaptive=true,margin=.3}}
s.ready.strike=false
assert(not ns.MeterReview(s,"strike","BUILD",nil,10))
s.ready.strike=true s.usable.strike=false
assert(not ns.MeterReview(s,"strike","BUILD",nil,11))
assert(ns.monitor.locked==2)
w.clean() print("Opus unavailable passed.")
