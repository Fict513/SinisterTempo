local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.tickDelay,a.tickGain,a.tickPeriod=.5,20,2 a.energy=25 a.cp=0 a.reaction=.3
local r=assert(ns.LabRun(a)) assert(r.times[1]>=.5)
a.tickDelay=2 assert(ns.LabRun(a).times[1]>r.times[1])
w.clean() print("Cadence reactiontick passed.")
