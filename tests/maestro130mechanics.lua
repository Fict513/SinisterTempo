local w,ns,m=dofile("tests/maestro130client.lua")()
local n=0
for id,b in pairs(ns.roster) do
    n=n+1
    if b.spell then
        local x={boss=b}
        ns.BossCast(x,b.spell,nil,w.time*1000)
        assert(not x.mechanic)
        ns.BossCast(x,b.spell,nil,(w.time+1)*1000)
        assert(x.mechanic==b.warning and x.planExpiry==w.time+1 and not x.interruptible)
    end
end
assert(n==225)
for id,spell in pairs({[11982]=19408,[12118]=19703,[10184]=22686}) do
    local x={boss=ns.ApexBoss({key=id.."/60/raid"})}
    ns.BossCast(x,spell,"",(w.time+2)*1000)
    assert(x.bossObserved and not x.mechanic and not x.interruptible)
end
assert(ns.ControlCast(nil,8399) and ns.IsHealingCast(nil,19775))
w.clean()
print("Maestro mechanics checks passed.")
