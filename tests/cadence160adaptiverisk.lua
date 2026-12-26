local make=dofile("tests/cadence160client.lua")
local w=make()
w.qualified()
w.mid()
w.finish()
for i=1,3 do
    assert(not w.mid().crescendoObservation and w.report().why:find("failed pull"))
    w.complete(1752,10,5)
end
local s=w.mid()
w.player=84
s=w.refresh()
assert(s.crescendoObservation.metric==4 and w.report().route:find("recent failed pull"))
w.complete(1752,10,5)
for i=5,12 do w.mid() w.complete(1752,10,5) end
w.mid()
w.player=84
s=w.refresh()
assert(s.crescendoObservation.metric==5 and w.report().failures==1)
w.finish()
print("Following the safety pause, Adaptive protects a wounded Rogue until twelve clean pulls restore normal weighting.")
