local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.first="riposte"
local r=assert(ns.LabRun(a))
assert(r.ripostes==1 and r.steps[1]=="riposte")
a.riposteReady=nil assert(not ns.LabRun(a))
w.clean() print("Cadence riposteready passed.")
