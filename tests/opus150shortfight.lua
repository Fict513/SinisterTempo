local w,ns,m=dofile("tests/maestro130client.lua")()
local x={hp=1,main=50,speed=2,avoid=0}
local a=assert(ns.SampleLab(x,8,55))
assert(a.clear==1 and a.damage==1 and a.seconds==0)
w.clean() print("Opus shortfight passed.")
