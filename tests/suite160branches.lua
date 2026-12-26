local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.known.rush=true
local t=ns.Sequence(a) assert(#t.rows==12 and t.best==t.rows[1] and t.skipped==0)
for _,x in ipairs(t.rows) do
    if x.held then assert(not x.input.known.rush) end
    if x.first then assert(x.run.ripostes==1) end
end
assert(a.known.rush and not a.finishMode)
w.clean() print("Cadence branches passed.")
