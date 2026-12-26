local w,ns,m=dofile("tests/maestro130client.lua")()
-- The Stockade
local expected={[1706]="Defias Prisoner",[1707]="Defias Captive",[1708]="Defias Inmate",[1711]="Defias Convict",[1715]="Defias Insurgent",[1720]="Bruegal Ironknuckle"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==717 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone717 passed.")
