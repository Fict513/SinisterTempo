local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.known={} a.riposteReady=false
local r=ns.Sequence(a) assert(#r.rows==1 and r.skipped==2 and r.delta==0)
a.finishMode="unknown" assert(not ns.LabRun(a))
w.clean() print("Cadence skip passed.")
