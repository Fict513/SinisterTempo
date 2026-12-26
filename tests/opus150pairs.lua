local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
ns.apex.sample.talents={efficient=0,sliceTalent=1,lethality=4}
for id=301,303 do
    ns.RecordPiece(16,id,nil,40,2.4,7)
    ns.RecordPiece(17,id,nil,20,1.4,7)
end
local o=assert(ns.ArsenalRanking("boss"))
assert(#o.gear==13 and o.skipped==3 and o.best.partial)
for j=2,#o.gear do assert(o.gear[j].run.dps<=o.gear[j-1].run.dps) end
w.clean() print("Opus pairs passed.")
