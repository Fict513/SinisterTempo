local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.avoid=.3 a.dodge=.1 a.parry=.08
local r=ns.SampleLab(a,1000,317)
assert(r.n==1000 and r.misses>0 and r.dodges>0 and r.parries>0 and r.unsplit==0)
w.clean() print("Cadence seeded passed.")
