local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
ns.apex.sample.talents={efficient=0,sliceTalent=1,lethality=4}
w.link="308" w.hover()
local o=assert(ns.ArsenalRanking("dungeon"))
assert(#o.gear>=2 and m.pieces[16][1].speed>0 and o.a.pack==3 and o.a.seconds==45)
assert(ns.apex.sample.cp==1)
w.clean() print("Opus tooltip passed.")
