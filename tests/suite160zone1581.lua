local w,ns,m=dofile("tests/maestro130client.lua")()
-- Deadmines
local expected={[598]="Defias Miner",[622]="Goblin Engineer",[634]="Defias Overseer",[636]="Defias Blackguard",[641]="Goblin Woodcarver",[657]="Defias Pirate",[1725]="Defias Watchman",[1729]="Defias Evoker",[1731]="Goblin Craftsman",[1732]="Defias Squallshaper"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==1581 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone1581 passed.")
