local make=dofile("tests/cadence160client.lua")
-- The same combat frame, price, cooldowns and enemy band at different
-- CP used to retrieve the same cached hold. No other input changes.
local w=make("velocity",7,{fight="level",threshold=3,autoFinish=false,levelDirect=true},function(w) w.maximum=100 end)
w.cadence("shadow")
w.gap=.5
local function closing()
    w.begin()
    w.cast(1752)
    w.cp,w.energy=1,60
    w.hit(80,1)
    w.hit(60,1)
    w.hit(18,1)
    local s=w.last
    s.swingDelay=.2
    w.ns.CrescendoChoice(s,"strike","BUILD","ADAPT_CLOSE",w.time)
    return s
end
for i=1,8 do
    closing()
    if i%2==0 then w.cast(1752) end
    w.hit(0,.2)
    w.finish()
end
w.replay(24,function(row,i,fast) row.gap=fast and .5 or 1.5 end)
local s=closing()
local a=s.crescendoObservation
assert(a.slot=="swingChoice" and a.shadow==5 and a.result.n==12)
local count=w.report().comparisons
s.cp=2
w.ns.CrescendoChoice(s,"strike","BUILD","ADAPT_CLOSE",w.time)
local b=s.crescendoObservation
assert(b.band==a.band and b.context==a.context and b.cp==2 and b.base==a.base)
assert(b.result~=a.result and b.result.n==0 and not b.shadow and w.report().comparisons==count+1)
s.cp=1
w.ns.CrescendoChoice(s,"strike","BUILD","ADAPT_CLOSE",w.time)
assert(s.crescendoObservation.result==a.result and w.report().comparisons==count+1)
w.finish()
print("Swing comparisons isolate current CP within the same decision and reuse the correct cache entry on return.")
