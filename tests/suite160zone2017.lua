local w,ns,m=dofile("tests/maestro130client.lua")()
-- Stratholme
local expected={[10381]="Ravaged Cadaver",[10382]="Mangled Cadaver",[10391]="Skeletal Berserker",[10398]="Thuzadin Shadowcaster",[10399]="Thuzadin Acolyte",[10400]="Thuzadin Necromancer",[10405]="Plague Ghoul",[10406]="Ghoul Ravener",[10408]="Rockwing Gargoyle"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==2017 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone2017 passed.")
