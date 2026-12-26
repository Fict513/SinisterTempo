local w,ns,m=dofile("tests/maestro130client.lua")()
ns.apex.responses={kick={n=4,median=.5},strike={n=5,median=.2,upper=.35},evis={n=9,median=.62,upper=.9}}
assert(ns.ResponseBudget("kick")==nil and math.abs(ns.ResponseBudget("strike")-.28)<.001)
assert(ns.ResponseBudget("evis")==.60)
w.env.GetNetStats=function() return 0,0,10,219 end
ns.PulseEvent("PLAYER_REGEN_DISABLED")
assert(math.abs(ns.ResponseBudget("strike")-.28)<.001)
w.clean() print("Recital response passed.")
