local make=dofile("tests/cadence160client.lua")
local w=make()
w.seed(nil,4096)
local s=w.mid()
local n=w.report().comparisons
local original=w.ns.CadenceCompare
local calls=0
w.ns.CadenceCompare=function(r,...)
    assert(#r.peers<=128)
    calls=calls+1
    return original(r,...)
end
local started=os.clock()
for i=1,1000 do
    w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
end
local elapsed=os.clock()-started
assert(calls==0 and w.report().comparisons==n)
print(("4096 kills offline    %.2f us per cached CadenceChoice only"):format(elapsed*1000))
for hp=50,100,10 do
    w.player=hp
    for energy=45,100,5 do
        s.energy=energy
        w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
    end
end
assert(s.crescendoObservation.shadow==1)
s.energy=73
w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
assert(w.report().comparisons==24 and calls==24-n and w.report().why:find("budget"))
w.finish()
print("With 4,096 kills, 1,000 identical decisions make zero new comparisons. Changed conditions stop at 24.")
