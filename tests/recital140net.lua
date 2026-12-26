local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.GetNetStats=function() return 0,0,100,260 end
ns.PulseEvent("PLAYER_REGEN_DISABLED")
assert(ns.ResponseBudget("kick")==.26)
local p={config={adaptive=true},regen=10}
local model={margin=.1}
ns.PulsePrepare(p,model,"strike")
assert(p.networkDelay==.26 and model.margin==.26 and model.personalPool<0)
w.time=w.time+46
assert(not ns.ResponseBudget("kick"))
w.clean() print("Recital net passed.")
