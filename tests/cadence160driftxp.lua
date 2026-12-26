local make=dofile("tests/cadence160client.lua")
local w=make("velocity")
w.seed(function(x,i,fast)
    x.xp=100
    if i>40 and fast then x.gap=12 end
end,48)
local s=w.mid()
assert(s.crescendoObservation.metric==7 and w.report().confidence=="Unclear")
assert(w.report().drift==1 and w.report().why:find("no longer agree") and not s.crescendoObservation.shadow)
w.finish()
print("A recent XP/h reversal driven only by return gaps vetoes old speed evidence.")
