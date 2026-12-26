local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true},model={tickDelay=.2,tickPeriod=2,tickGain=20,speed=2.2,offSpeed=1.3},swingDelay=.25,offDelay=.6,energy=90,maximum=100,networkDelay=.3,cp=2,melee=true}
ns.ResponseBudget=function() return .2 end
local d=ns.monitor
local function show(k,t)
    s.previewPlan={steps={"strike",k}} s.nextMove=k
    ns.SettlePreview(s,t)
    return s.nextMove
end
assert(show("strike",1) and show("slice",1.1))
assert(not show("strike",1.15) and not show("strike",1.21))
assert(show("strike",1.34))
ns.ClockReset("PLAYER_TARGET_CHANGED") assert(show("slice",1.35))
w.clean() print("Cadence flicker passed.")
