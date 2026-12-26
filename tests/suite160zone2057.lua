local w,ns,m=dofile("tests/maestro130client.lua")()
-- Scholomance
local expected={[10470]="Scholomance Neophyte",[10471]="Scholomance Acolyte",[10472]="Scholomance Occultist",[10477]="Scholomance Necromancer",[10478]="Splintered Skeleton",[10480]="Unstable Corpse",[10481]="Reanimated Corpse",[10485]="Risen Aberration",[10486]="Risen Warrior"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==2057 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone2057 passed.")
