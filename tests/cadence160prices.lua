local make=dofile("tests/cadence160client.lua")
local w=make()
w.seed()
local s=w.mid()
local r=w.ns.CrescendoPull(s,w.time)
local original=w.ns.CadenceContext(s,r,w.time)
assert(original==s.crescendoObservation.context)
for _,field in ipairs({"strikeCost","evisCost","backstabCost"}) do
    local old=s.model[field]
    s.model[field]=(old or 40)+1
    assert(w.ns.CadenceContext(s,r,w.time)~=original)
    for _,invalid in ipairs({0,1.5,128,math.huge}) do
        s.model[field]=invalid
        assert(not w.ns.CadenceContext(s,r,w.time))
    end
    s.model[field]=old
end
s.cost=s.cost or {}
s.cost.slice=27
assert(w.ns.CadenceContext(s,r,w.time)~=original)
w.finish()
print("Distinct current Energy prices are separate observations. Unsupported prices cannot create a match.")
