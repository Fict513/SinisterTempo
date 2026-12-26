local w,ns,m=dofile("tests/maestro130client.lua")()
local t={main=88,speed=2.4,strikeCost=42,talents={efficient=1},hp=850,pack=2,pulls=3}
local x=ns.NewMix(t)
ns.ChangeMix("efficient")
assert(x.b.strikeCost==40 and x.a.strikeCost==42 and t.talents.efficient==1)
ns.ChangeMix("efficient")
assert(x.b.strikeCost==45)
for i=1,27 do
    for _,k in ipairs({"lethality","sliceTalent","pack","burst","pulls","hp+","threshold","speed-","off+","blade","slice"}) do ns.ChangeMix(k) end
    local _,a,b,err=ns.MixResults()
    assert(a and b,err)
    assert(x.a.hp==x.b.hp and x.a.pack==x.b.pack and x.a.pulls==x.b.pulls and x.b.burstFrom<=x.a.pulls)
end
w.combat=true
assert(ns.ChangeMix("hp-")==nil and ns.MixResults()==nil and not ns.NewMix(t))
w.clean()
print("Maestro sandbox checks passed.")
