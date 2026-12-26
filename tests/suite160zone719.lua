local w,ns,m=dofile("tests/maestro130client.lua")()
-- Blackfathom Deeps
local expected={[4799]="Fallenroot Hellcaller",[4805]="Blackfathom Sea Witch",[4807]="Blackfathom Myrmidon",[4809]="Twilight Acolyte",[4810]="Twilight Reaver",[4811]="Twilight Aquamancer",[4812]="Twilight Loreseeker",[4813]="Twilight Shadowmage",[4814]="Twilight Elementalist"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==719 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone719 passed.")
