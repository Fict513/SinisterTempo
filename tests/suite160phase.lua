local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.seconds=.75
assert(ns.LabRun(a).swings==0)
a.swingDelay=.4 a.offDelay=.7 assert(ns.LabRun(a).swings==2)
a.offDelay=.8 assert(ns.LabRun(a).swings==1)
w.clean() print("Cadence phase passed.")
