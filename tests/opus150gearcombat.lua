local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
ns.apex.sample.talents={efficient=0,sliceTalent=1,lethality=4}
w.combat=true
ns.RecordPiece(16,303,nil,10,1,7)
assert(not m.pieces and not ns.ArsenalRanking("level") and not ns.SendRanking("coats"))
w.clean() print("Opus gearcombat passed.")
