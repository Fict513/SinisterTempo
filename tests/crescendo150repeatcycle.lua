local make=dofile("tests/crescendo150client.lua")
local w=make()
w.command("crescendo shadow")
local function repeatSpend()
    w.mid()
    w.cast(2098)
    w.cp=0
    w.hit(770,1)
    for j=1,3 do
        w.cast(1752)
        w.cp=j
        w.hit(770-j*30,1)
    end
    return w.last
end
for i=1,4 do
    local s=repeatSpend()
    assert(s.crescendoObservation.slot=="again3")
    local x=w.complete(i%2==1 and 1752 or 2098,i%2==1 and 12 or 16)
    assert(x.choice3 and x.again3 and x.choice3~=x.again3)
end
w.replay(24)
w.command("crescendo on")
for i=1,4 do
    local s=repeatSpend()
    assert((s.crescendoKey=="strike")==(i==4),w.status().why)
    w.complete(1752,12)
end
assert(w.status().changes==1)
print("A second finisher cycle learns separately from the opener and can change a later repeat decision.")
