local w,ns,m=dofile("tests/maestro130client.lua")()
-- Blackrock Depths
local expected={[8889]="Anvilrage Overseer",[8890]="Anvilrage Warden",[8891]="Anvilrage Guardsman",[8892]="Anvilrage Footman",[8893]="Anvilrage Soldier",[8894]="Anvilrage Medic",[8895]="Anvilrage Officer",[8897]="Doomforge Craftsman",[8898]="Anvilrage Marshal"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==1584 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone1584 passed.")
