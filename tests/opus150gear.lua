local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
ns.apex.sample.talents={efficient=0,sliceTalent=1,lethality=4}
local o=assert(ns.ArsenalRanking("level"))
assert(#o.gear==1 and #o.coats==9 and #o.talents==3)
assert(o.a.pair=="101/102" and o.a.cp==0 and o.a.energy==100)
w.clean() print("Opus gear passed.")
