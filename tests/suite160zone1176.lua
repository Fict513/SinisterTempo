local w,ns,m=dofile("tests/maestro130client.lua")()
-- Zul'Farrak
local expected={[5648]="Sandfury Shadowcaster",[5649]="Sandfury Blood Drinker",[5650]="Sandfury Witch Doctor",[7246]="Sandfury Shadowhunter",[7247]="Sandfury Soul Eater",[7268]="Sandfury Guardian",[7274]="Sandfury Executioner",[7797]="Ruuzlu",[8095]="Sul'lithuz Sandcrawler"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==1176 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone1176 passed.")
