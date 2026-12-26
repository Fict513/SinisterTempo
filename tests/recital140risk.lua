local w,ns,m=dofile("tests/maestro130client.lua")()
local i={hp=400,main=40,speed=2}
assert(ns.LabRun(i).riskKnown==false)
i.incoming=12
assert(ns.LabRun(i).riskKnown==false)
i.incoming=500
local partial=ns.LabRun(i)
assert(not partial.riskKnown and partial.taken>i.hp and partial.clear>.99)
i.playerHP=300
assert(ns.LabRun(i).riskKnown)
i.incoming,i.playerHP=0,nil
assert(ns.LabRun(i).riskKnown and ns.LabRun(i).risk==0)
i.upgrade={main=50}
assert(ns.LabCompare(i).upgrade.riskKnown)
w.clean() print("Recital risk passed.")
