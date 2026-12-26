local make=dofile("tests/cadence160client.lua")
local w=make()
w.seed()
local s=w.mid()
local a=s.crescendoObservation
assert(a.shadow)
local function choose(now)
    w.ns.CrescendoChoice(s,"evis","SPEND",nil,now)
    return s.crescendoObservation
end
local b=choose(w.time+.1)
assert(b and b.context==a.context and b.result==a.result)
s.planExpiry=nil
local c=choose(w.time+3)
assert(c and c.band==a.band and c.context~=a.context and c.result.n==0 and not c.shadow)
w.finish()
print("A different combat-time band isolates an otherwise identical decision.")
