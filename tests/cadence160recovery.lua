local make=dofile("tests/cadence160client.lua")
local w=make("survivor")
w.seed(function(x,i,fast)
    x.loss=fast and 9 or 10
    x.gap=fast and 2 or 7
    x.seconds=fast and 14 or 10
end)
w.cadence("on")
for i=1,4 do
    local s=w.mid()
    local t=w.report()
    assert(t.metric=="recovery time" and t.source:find("travel") and t.confidence=="Strong")
    assert(s.crescendoObservation.metric==9 and t.checks==i-1)
    assert((s.crescendoKey=="strike")==(i==4))
    w.complete(1752,14,9)
end
assert(w.report().changes==1)
print("Survivor breaks close health ties using observed recovery. A separate shadow gate protects live changes.")
