local w,ns,m=dofile("tests/maestro130client.lua")()
-- Scarlet Monastery
local expected={[4286]="Scarlet Soldier",[4287]="Scarlet Gallant",[4288]="Scarlet Beastmaster",[4289]="Scarlet Evoker",[4290]="Scarlet Guardsman",[4291]="Scarlet Diviner",[4292]="Scarlet Protector",[4294]="Scarlet Sorcerer",[4295]="Scarlet Myrmidon",[4296]="Scarlet Adept"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==796 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone796 passed.")
