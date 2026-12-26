local make=dofile("tests/cadence160client.lua")
local w=make("survivor")
w.seed(function(x,i,fast)
    x.loss=10
    x.gap=fast and 2 or 7
    if i==3 then x.gap=nil end
end)
local s=w.mid()
assert(w.report().metric=="health loss" and w.report().cycleSamples==23)
assert(not s.crescendoObservation.shadow and w.report().confidence=="Unclear")
w.finish()
print("Survivor needs at least twelve measured returns per choice to break a health tie.")
