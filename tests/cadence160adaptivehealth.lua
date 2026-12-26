local make=dofile("tests/cadence160client.lua")
local w=make()
w.seed()
local s=w.mid()
assert(s.crescendoObservation.metric==5 and w.report().route:find("Repeated"))
w.player=80
s=w.refresh()
assert(s.crescendoObservation.metric==4 and w.report().route:find("large health drop"))
assert(not s.crescendoObservation.shadow)
w.player=81
s=w.refresh()
assert(s.crescendoObservation.metric==5)
w.player=44
s=w.refresh()
assert(not s.crescendoObservation and not s.crescendoKey)
w.finish()
print("Adaptive re-evaluates the 20-point health-drop boundary and stops personal comparisons below 45% HP.")
