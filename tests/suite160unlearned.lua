local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.known.rupture=nil a.first="rupture" assert(not ns.LabRun(a))
a.known.rupture=true a.ruptureID=1 assert(not ns.LabRun(a))
a.ruptureID=8640 a.cp=0 assert(not ns.LabRun(a))
w.clean() print("Cadence unlearned passed.")
