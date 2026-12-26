local w,ns,m=dofile("tests/maestro130client.lua")()
-- Uldaman
local expected={[4847]="Shadowforge Relic Hunter",[4848]="Shadowforge Darkcaster",[4849]="Shadowforge Archaeologist",[4850]="Stonevault Cave Lurker",[4851]="Stonevault Rockchewer",[4852]="Stonevault Oracle",[4853]="Stonevault Geomancer",[4855]="Stonevault Brawler",[4857]="Stone Keeper"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==1337 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone1337 passed.")
