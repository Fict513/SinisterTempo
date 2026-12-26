local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
ns.apex.sample.talents={efficient=0,sliceTalent=1,lethality=4}
for id=301,305 do ns.RecordPiece(16,id,nil,20,2.1,7) end
ns.RecordPiece(16,304,nil,30,2.1,7)
assert(#m.pieces[16]==3 and m.pieces[16][1].id==304)
ns.ResetOutfit()
assert(not m.pieces and not m.ranking)
w.clean() print("Opus pool passed.")
