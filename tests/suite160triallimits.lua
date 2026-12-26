local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
for _,n in ipairs({0,7,8.5,1001}) do assert(not ns.LabSampler(a,n,3)) end
assert(not ns.LabSampler(a,8,0))
local s=ns.LabSampler(a,8,10) assert(not s(0) and not s(1001))
w.combat=true assert(s(5)==nil and not ns.StartTrials(32,1))
w.clean() print("Cadence triallimits passed.")
