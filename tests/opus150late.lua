local w,ns,m=dofile("tests/maestro130client.lua")()
local s={melee=true,valid=true,known={strike=1},ready={strike=true},usable={strike=true},cost={strike=45},energy=45,config={adaptive=true,margin=.3}}
s.castEnd=11
for _,t in ipairs({10.9,10.95}) do ns.MeterReview(s,"kick","INTERRUPT",nil,t) end
assert(ns.monitor.late==1)
ns.MeterEvent("PLAYER_TARGET_CHANGED",10.96)
ns.MeterReview(s,"kick","INTERRUPT",nil,10.97)
assert(ns.monitor.late==2)
w.clean() print("Opus late passed.")
