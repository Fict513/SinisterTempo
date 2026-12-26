local w,ns,m=dofile("tests/maestro130client.lua")()
local d=ns.monitor
ns.MeterEnd({interrupts={ready=4,responses=2}})
ns.MeterEnd({partial=true,interrupts={ready=4,responses=1}})
assert(d.unanswered==2 and d.kicks==2 and d.opportunities==4)
w.clean() print("Opus windows passed.")
