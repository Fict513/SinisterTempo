local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.known.rush,a.known.blade,a.known.cold=true,true,true
local t=ns.Sequence(a)
assert(#t.rows==48)
for _,x in ipairs(t.rows) do if x.held then for _,k in ipairs(x.run.steps) do assert(k~="blade" and k~="cold" and k~="rush") end end end
w.clean() print("Cadence cooldowns passed.")
