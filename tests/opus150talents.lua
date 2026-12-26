local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
ns.apex.sample.talents={efficient=0,sliceTalent=1,lethality=4}
ns.apex.sample.talents={efficient=2,lethality=5,sliceTalent=2}
local o=assert(ns.ArsenalRanking("boss"))
assert(#o.talents==1 and o.talents[1].input.talents.sliceTalent==3)
local mix=assert(ns.SendRanking("talents"))
assert(mix.a.talents.sliceTalent==2 and mix.b.talents.sliceTalent==3)
w.clean() print("Opus talents passed.")
