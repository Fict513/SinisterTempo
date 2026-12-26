local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true},model={tickDelay=.2,tickPeriod=2,tickGain=20,speed=2.2,offSpeed=1.3},swingDelay=.25,offDelay=.6,energy=90,maximum=100,networkDelay=.3,cp=2,melee=true}
ns.ResponseBudget=function() return .2 end
local d=ns.monitor
for _,k in ipairs({"PLAYER_REGEN_ENABLED","PLAYER_EQUIPMENT_CHANGED","PLAYER_REGEN_DISABLED","PLAYER_DEAD","UNIT_ATTACK_SPEED","ADDON_RESTRICTION_STATE_CHANGED","PLAYER_LEAVING_WORLD"}) do
    ns.Disruption("MISS",2) ns.ClockReset(k) assert(not d.disruption,k)
end
w.clean() print("Cadence clockevents passed.")
