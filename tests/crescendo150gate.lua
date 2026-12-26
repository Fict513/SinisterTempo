local make=dofile("tests/crescendo150client.lua")
local w=make()
w.seed()
w.command("crescendo on")
for i=1,3 do
    local s=w.mid()
    assert(not s.crescendoKey and w.status().checks==i-1)
    local n=w.status().comparisons
    for j=1,15 do assert(not w.refresh().crescendoKey) end
    assert(w.status().comparisons==n and w.status().checks==i-1)
    w.complete(1752,10,5)
end
assert(w.mid().crescendoKey=="strike" and w.status().checks==3)
for i=1,20 do assert(w.refresh().crescendoKey=="strike") end
assert(w.status().changes==1)
w.finish()
print("Three independent completed checks are required even with immediate live opt-in. Repaints never count twice.")
