local w,ns,m=dofile("tests/maestro130client.lua")()
-- Shadowfang Keep
local expected={[3853]="Shadowfang Moonwalker",[3855]="Shadowfang Darksoul",[3857]="Shadowfang Glutton",[3861]="Bleak Worg",[3862]="Slavering Worg",[3863]="Lupine Horror",[3873]="Tormented Officer",[3875]="Haunted Servitor",[3877]="Wailing Guardsman"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==209 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone209 passed.")
