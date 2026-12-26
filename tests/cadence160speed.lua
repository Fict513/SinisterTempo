local make=dofile("tests/cadence160client.lua")
local w=make()
w.seed()
local s=w.mid()
local a=s.crescendoObservation
local speed=s.model.speed
s.model.speed=speed+.2
w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
local b=s.crescendoObservation
assert(b.context~=a.context and not b.shadow and b.result.n==0)
for _,invalid in ipairs({0,-1,math.huge,0/0}) do
    s.model.speed=invalid
    w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
    assert(not s.crescendoObservation)
end
s.model.speed=nil
w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
assert(not s.crescendoObservation)
w.finish()
print("Different swing speeds do not share a comparison. Missing or invalid public speed keeps the normal choice.")
