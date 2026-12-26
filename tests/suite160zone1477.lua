local w,ns,m=dofile("tests/maestro130client.lua")()
-- Sunken Temple
local expected={[5226]="Murk Worm",[5256]="Atal'ai Warrior",[5259]="Atal'ai Witch Doctor",[5263]="Mummified Atal'ai",[5267]="Unliving Atal'ai",[5269]="Atal'ai Priest",[5270]="Atal'ai Corpse Eater",[5271]="Atal'ai Deathwalker",[5273]="Atal'ai High Priest"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==1477 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone1477 passed.")
