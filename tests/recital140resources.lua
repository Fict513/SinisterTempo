-- Lockouts rejected by Energy get fresh checks when Energy falls, even
-- if no cooldown event came in between the two snapshots.
local w=dofile("tests/client.lua")("ROGUE",{preset="pack",burst=true,dagger=true})
for _,id in ipairs({53,13877,14251,14177,13750,1329549,1766}) do w.learned[id]=true end
w.cost[53],w.cost[13877],w.cost[14251]=60,25,10
w.cp,w.expires,w.energy=2,w.time+14,80
w.login()
local ns=w.ns
local hi=ns.Snapshot()
assert(not hi.ready.cold and not hi.ready.rush and not hi.ready.shank)
w.energy=25
local lo=ns.Snapshot()
assert(lo.ready.rush and lo.ready.shank and not lo.ready.cold)
w.cp=5
local fin=ns.Snapshot()
assert(fin.ready.cold)
assert(w.forbiddenCalls+w.protectedOps==0)
print("Fresh cooldown observations on Energy and combo point changes passed.")
