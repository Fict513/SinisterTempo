local w,ns,m=dofile("tests/maestro130client.lua")()
local calls=0
w.env.UpdateAddOnMemoryUsage=function() calls=calls+1 end
w.env.GetAddOnMemoryUsage=function(name) assert(name=="SinisterTempo") return calls*100 end
w.command("calibration")
assert(calls==1)
w.clickKey("sample")
assert(calls==2 and ns.PulseStatus().memory:match("%+100"))
w.combat=true
assert(not ns.PulseMemory() and calls==2)
w.clean() print("Recital memory passed.")
