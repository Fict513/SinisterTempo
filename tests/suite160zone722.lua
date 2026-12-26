local w,ns,m=dofile("tests/maestro130client.lua")()
-- Razorfen Downs
local expected={[7328]="Withered Reaver",[7329]="Withered Quilguard",[7332]="Withered Spearhide",[7333]="Withered Battle Boar",[7335]="Death's Head Geomancer",[7337]="Death's Head Necromancer",[7341]="Skeletal Frostweaver",[7342]="Skeletal Summoner",[7343]="Splinterbone Skeleton"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==722 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone722 passed.")
