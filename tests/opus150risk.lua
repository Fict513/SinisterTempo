local w,ns,m=dofile("tests/maestro130client.lua")()
local i={main=85,off=28,speed=2.6,offSpeed=1.5,hp=2200,known={slice=true},energy=80,cp=2,crit=.22,avoid=.12,bonus=.3,poison="instant",offPoison="deadly"}
assert(not ns.SampleLab(i,16,1).riskKnown)
i.playerHP=70 i.incoming=500
local a=ns.SampleLab(i,16,1)
assert(a.riskKnown and a.risk==1 and a.clear==0)
w.clean() print("Opus risk passed.")
