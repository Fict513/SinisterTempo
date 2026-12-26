local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.seconds=7
local r=ns.LabRun(a) a.reaction=.55
local t=ns.LabRun(a) assert(t.times[2]>r.times[2] and t.actions<=r.actions)
a.reaction=2.01 assert(not ns.LabRun(a))
w.clean() print("Cadence reaction passed.")
