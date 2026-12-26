local w,ns,m=dofile("tests/maestro130client.lua")()
local s={melee=true,valid=true,known={strike=1},ready={strike=true},usable={strike=true},cost={strike=45},energy=45,config={adaptive=true,margin=.3}}
local k,a=ns.MeterReview(s,"strike","BUILD",nil,10)
assert(k=="strike" and a=="BUILD")
s.energy=44
k,a=ns.MeterReview(s,"strike","BUILD",nil,11)
assert(k=="strike" and a=="WAIT" and s.veto and ns.monitor.veto==1)
w.clean() print("Opus price passed.")
