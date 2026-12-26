local w,ns,m=dofile("tests/maestro130client.lua")()
local i={main=85,off=28,speed=2.6,offSpeed=1.5,hp=2200,known={slice=true},energy=80,cp=2,crit=.22,avoid=.12,bonus=.3,poison="instant",offPoison="deadly"}
i.avoid=0 i.crit=0 i.bonus=0 i.poison="none" i.offPoison="none"
local a=assert(ns.SampleLab(i,16,987))
assert(a.low==a.high and a.avoids==0 and a.poison==0)
w.clean() print("Opus norolls passed.")
