local make=dofile("tests/crescendo150client.lua")
local w=make(7,{fight="long",threshold=3,autoFinish=true,levelDirect=false})
w.command("crescendo shadow")
local function moment(seconds)
    w.expires=w.time+4+seconds
    return w.mid(5)
end
for i=1,4 do
    local s=moment(4.8)
    assert(s.crescendoObservation.slot=="choice5" and w.key=="evis")
    w.complete(i%2==1 and 5171 or 2098,i%2==1 and 10 or 14,10)
end
w.replay(24)
w.command("crescendo on")
for i=1,4 do
    local s=moment(4.8)
    assert((s.crescendoKey=="slice")==(i==4),w.status().why)
    if i==4 then assert(w.icon()==5171 and w.reason=="REFRESH" and not s.plan and not s.nextMove) end
    w.complete(5171,10,10)
end
assert(not moment(12).crescendoKey and w.key=="evis")
w.complete(2098,14)
assert(not moment(1).crescendoKey and w.key=="slice")
w.finish()
print("A matched early Slice refresh competes with direct damage only inside the upkeep window. Urgent renewal is preserved.")
