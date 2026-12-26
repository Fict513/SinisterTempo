local make=dofile("tests/cadence160client.lua")
local w=make("assassin")
w.seed(function(x,i,fast)
    x.dps=fast and 205 or 150
    if i>40 and fast then x.loss=25 end
end,48)
local s=w.mid()
local t=w.report()
assert(t.metric=="personal DPS" and t.drift==1 and t.why:find("Recent pulls"))
assert(not s.crescendoObservation.shadow)
for i=1,30 do w.refresh() end
assert(w.report().drift==1)
w.finish()
print("Recent health deterioration vetoes a DPS lead and repainting does not multiply drift incidents.")
