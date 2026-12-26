local w,ns,m=dofile("tests/maestro130client.lua")()
local i={main=85,off=28,speed=2.6,offSpeed=1.5,hp=2200,known={slice=true},energy=80,cp=2,crit=.22,avoid=.12,bonus=.3,poison="instant",offPoison="deadly"}
ns.NewMix(i,"Synthetic")
ns.ChangeMix("main+")
local o=assert(ns.ArsenalRanking("boss"))
assert(o.source:match("Synthetic") and #o.gear==2 and o.a.hp==1e8)
assert(#o.talents==0 and not ns.SendRanking("talents"))
w.clean() print("Opus practice passed.")
