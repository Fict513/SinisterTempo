local w,ns,m=dofile("tests/maestro130client.lua")()
local i={main=85,off=28,speed=2.6,offSpeed=1.5,hp=2200,known={slice=true},energy=80,cp=2,crit=.22,avoid=.12,bonus=.3,poison="instant",offPoison="deadly"}
for _,n in ipairs({0,7,8.1,1001,math.huge}) do assert(not ns.SampleLab(i,n,1)) end
assert(not ns.SampleLab(i,8,0) and not ns.SampleLab(i,8,2147483647))
assert(ns.SampleLab(i,8,1) and ns.SampleLab(i,1000,2147483646))
w.clean() print("Opus trialbounds passed.")
