local w,ns,m=dofile("tests/maestro130client.lua")()
for j=1,4 do ns.PulseClock("tick",.09) ns.PulseClock("main",-.12) end
local i={tickPeriod=2,tickDelay=1.5,margin=.3}
local s={swingDelay=.1,tickFirst=true,config={adaptive=true}}
ns.PulsePrepare(s,i,"strike")
assert(i.tickDelay>1.5 and i.tickDelay<=1.57 and not s.swingDelay and s.tickUncertain)
ns.PulseEvent("PLAYER_EQUIPMENT_CHANGED")
assert(ns.pulse.tickN==0 and ns.pulse.swingN==0)
w.clean() print("Recital clocks passed.")
