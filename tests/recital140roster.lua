local w,ns,m=dofile("tests/maestro130client.lua")()
local count=0
for id,n in pairs(ns.roster) do
    count=count+1
    assert(n.name and #n.hint>10 and ns.ApexBoss({key=id.."/60/raid"})==n)
    assert(not ns.ApexBoss({key=id.."/60/field"}))
end
assert(count==150 and ns.roster[11983].name=="Firemaw" and ns.roster[11486].name=="Prince Tortheldrin")
w.clean() print("Recital roster passed.")
