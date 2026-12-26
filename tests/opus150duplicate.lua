local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
ns.apex.sample.talents={efficient=0,sliceTalent=1,lethality=4}
for j=11,12 do ns.RecordPiece(j,500,nil) ns.OutfitEdit("add "..j) end
local o,why=ns.ArsenalRanking("boss")
assert(not o and why:match("Duplicate"))
w.clean() print("Opus duplicate passed.")
