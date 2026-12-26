local w,ns,m=dofile("tests/maestro130client.lua")()
local a={main=60,speed=2,hp=50000,off=25,offSpeed=1.5,cp=3,energy=100,crit=0,avoid=0,seconds=25,known={slice=true,rupture=true,riposte=true},ruptureID=8640,riposteReady=true}
a.first,a.ruptureID="rupture",11274
for cp,total in ipairs({124,179,244,319,404}) do
    a.cp,a.seconds=cp,cp*2+6
    local r=assert(ns.LabRun(a))
    assert(math.abs(r.bleed-total)<.0001 and r.steps[1]=="rupture",cp.." "..r.bleed)
    a.seconds=a.seconds-.01
    assert(math.abs(ns.LabRun(a).bleed-total*(cp+2)/(cp+3))<.0001)
end
w.clean() print("Cadence bleedrank5 passed.")
