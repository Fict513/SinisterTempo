local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.avoid=.15 a.bonus=.12
local sample=assert(ns.LabSampler(a,101,23))
local t=ns.SampleLab(a,101,23)
local ok,err,n=sample(17) assert(ok==false and n==17)
for j=1,4 do assert(sample(17)==false) end
local r=sample(17) assert(r.dps==t.dps and r.damage==t.damage and sample(1)==r)
w.clean() print("Cadence chunks passed.")
