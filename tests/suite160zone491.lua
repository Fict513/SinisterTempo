local w,ns,m=dofile("tests/maestro130client.lua")()
-- Razorfen Kraul
local expected={[4427]="Ward Guardian",[4435]="Razorfen Warrior",[4436]="Razorfen Quilguard",[4437]="Razorfen Warden",[4438]="Razorfen Spearhide",[4440]="Razorfen Totemic",[4442]="Razorfen Defender",[4512]="Rotting Agam'ar",[4514]="Raging Agam'ar"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==491 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone491 passed.")
