local w,ns,m=dofile("tests/maestro130client.lua")()
local i={main=85,off=28,speed=2.6,offSpeed=1.5,hp=2200,known={slice=true},energy=80,cp=2,crit=.22,avoid=.12,bonus=.3,poison="instant",offPoison="deadly"}
w.combat=true
assert(not ns.Trials(32,4) and not ns.SampleLab(i,256,24))
assert(not m.trials)
w.clean() print("Opus trialcombat passed.")
