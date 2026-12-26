local make=dofile("tests/cadence160client.lua")
local w=make()
w.seed()
local s=w.mid()
local first=s.crescendoObservation
for _,name in ipairs({"blade","rush","cold"}) do
    s.ready[name]=true
    w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
    local now=s.crescendoObservation
    assert(now.context~=first.context and now.band==first.band and now.result.n==0,name)
    s.ready[name]=nil
end
s.config.burst,s.config.rush=true,true
s.known.rush=13750
w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
assert(not s.crescendoObservation)
w.finish()
print("Burst availability participates in decision matching. Unknown enabled cooldown readiness vetoes the comparison.")
