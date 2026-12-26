local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
ns.apex.sample.talents={efficient=0,sliceTalent=1,lethality=4}
w.mh=555
local o,why=ns.ArsenalRanking("boss")
assert(not o and why:match("changed"))
assert(not m.ranking)
w.clean() print("Opus changed passed.")
