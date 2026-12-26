local w,ns,m=dofile("tests/maestro130client.lua")()
local i={main=85,off=28,speed=2.6,offSpeed=1.5,hp=2200,known={slice=true},energy=80,cp=2,crit=.22,avoid=.12,bonus=.3,poison="instant",offPoison="deadly"}
ns.NewMix(i,"Test")
local o=assert(ns.Trials(32,5))
assert(o.delta==0 and o.a.avoids>0 and o.a.dps>0)
ns.ChangeMix("main+")
assert(not m.trials and ns.Trials(32,5).delta~=0)
w.clean() print("Opus trials passed.")
