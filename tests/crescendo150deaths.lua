local make=dofile("tests/crescendo150client.lua")
local w=make()
w.qualified()
w.mid()
w.dead=true
w.event("PLAYER_DEAD")
w.event("PLAYER_DEAD")
w.dead=false
local t=w.finish()
assert(t.deaths==1 and t.failures==1 and t.kills==27)
w.ns.InitPlaybook()
for i=1,6 do
    assert(not w.mid().crescendoKey and w.status().why:find("failed pull"))
    w.complete(1752,10,5)
end
assert(w.mid().crescendoKey=="strike",w.status().why)
w.complete(1752,10,5)
assert(w.status().deaths==1)
w.clock=w.env.GetServerTime()+22*86400
w.ns.InitPlaybook()
assert(w.status().failures==0 and #w.ns.db.playbook.failures==0)
print("Death produces a single safety record, never a successful sample. Six clean kills restore eligibility.")
