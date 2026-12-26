local w,ns,m=dofile("tests/maestro130client.lua")()
-- Gnomeregan
local expected={[6206]="Caverndeep Burrower",[6207]="Caverndeep Ambusher",[6211]="Caverndeep Reaver",[6212]="Dark Iron Agent",[6218]="Irradiated Slime",[6219]="Corrosive Lurker",[6222]="Leprous Technician",[6223]="Leprous Defender",[6224]="Leprous Machinesmith"}
for id,name in pairs(expected) do
    local b=assert(ns.ApexBoss({key=id.."/24/party"}))
    assert(b.name==name and b.zone==721 and b.role and b.hint and not b.spell)
    assert(not ns.ApexBoss({key=id.."/24/field"}))
    local s={boss=b,ready={},usable={},config={adaptive=true},environment="party"}
    ns.RaidPlan(s,10)
    assert(not s.askKick and not s.raidCue and not s.interruptWindow and ns.ContextCue(s)==b.hint)
end
w.clean() print("Cadence zone721 passed.")
