local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
ns.apex.sample.talents={efficient=0,sliceTalent=1,lethality=4}
local o=assert(ns.ArsenalRanking("level"))
local mix=assert(ns.SendRanking("coats"))
local top=o.coats[1].input
assert(mix.b.poison==top.poison and mix.b.offPoison==top.offPoison)
assert(not ns.apex.sample.poison and mix.a~=mix.b)
w.clean() print("Opus coats passed.")
