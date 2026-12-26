local make=dofile("tests/cadence160client.lua")
local w=make()
w.qualified()
w.mid()
w.dead=true
w.event("PLAYER_DEAD")
w.dead=false
w.finish()
assert(w.report().deaths==1 and w.report().failures==1)
w.mob=600
local s=w.mid()
assert(s.crescendoObservation and not s.crescendoKey and not w.report().why:find("failed pull"))
w.complete(1752,10)
w.mob=510
assert(not w.mid().crescendoObservation and w.report().why:find("6 more clean kills"))
w.finish()
print("A different NPC neither inherits the death veto nor clears it for the original enemy.")
