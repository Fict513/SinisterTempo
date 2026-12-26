local make=dofile("tests/crescendo150client.lua")
local w=make(15)
w.command("crescendo shadow")
for i=1,4 do
    local s=w.mid(2)
    assert(w.key=="backstab" and s.crescendoObservation.mask==7)
    w.complete(i%2==1 and 1752 or 53,i%2==1 and 10 or 14)
end
w.replay(24)
w.command("crescendo on")
w.command("encore on")
for i=1,4 do
    local s=w.mid(2)
    assert(not s.encoreKey and (s.crescendoKey=="strike")==(i==4),w.status().why)
    w.complete(1752,10)
end
local u=dofile("tests/encore140client.lua")()
u.seed()
u.command("encore on")
u.command("crescendo on")
u.begin()
assert(u.last.encoreKey=="strike" and not u.last.crescendoKey and u.icon()==1752)
u.finish()
print("Dagger mid-fight alternatives coexist with the established Encore opening tie-break.")
