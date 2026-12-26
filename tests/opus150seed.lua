local w,ns,m=dofile("tests/maestro130client.lua")()
local i={main=85,off=28,speed=2.6,offSpeed=1.5,hp=2200,known={slice=true},energy=80,cp=2,crit=.22,avoid=.12,bonus=.3,poison="instant",offPoison="deadly"}
local a=assert(ns.SampleLab(i,48,15))
local b=assert(ns.SampleLab(i,48,15))
for k,v in pairs(a) do assert(b[k]==v,k) end
assert(a.low<=a.median and a.high>=a.median and a.high>a.low and a.poison>0)
w.clean() print("Opus seed passed.")
