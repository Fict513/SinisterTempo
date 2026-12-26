local make=dofile("tests/crescendo150client.lua")
local w=make()
w.qualified()
w.mid()
local t=w.finish()
assert(t.failures==1 and t.deaths==0 and t.kills==27 and #w.ns.db.playbook.rows==27)
w.ns.InitPlaybook()
for i=1,3 do
    assert(not w.mid().crescendoKey and w.status().why:find("failed pull"))
    w.complete(1752,10,5)
end
assert(w.mid().crescendoKey=="strike",w.status().why)
w.complete(1752,10,5)
assert(w.status().failures==1)
w.mob=800
w.begin()
w.finish()
assert(w.status().failures==1)
print("A damaged, abandoned enemy pauses personalization until three clean kills. Empty pulls do not count.")
