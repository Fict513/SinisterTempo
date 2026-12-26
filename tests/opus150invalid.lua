local w,ns,m=dofile("tests/maestro130client.lua")()
local i={main=85,off=28,speed=2.6,offSpeed=1.5,hp=2200,known={slice=true},energy=80,cp=2,crit=.22,avoid=.12,bonus=.3,poison="instant",offPoison="deadly"}
i.speed=0
local a,e=ns.SampleLab(i,16,10)
assert(not a and e)
i.speed=2.6 i.first="invalid"
assert(not ns.SampleLab(i,8,33))
w.clean() print("Opus invalid passed.")
