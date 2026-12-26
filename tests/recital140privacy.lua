local w,ns,m=dofile("tests/maestro130client.lua")()
for _,v in ipairs({w.secret,w.denied,0/0,99999,"40"}) do
    w.env.GetNetStats=function() return 0,0,20,v end
    ns.PulseEvent("PLAYER_ENTERING_WORLD")
    assert(not ns.ResponseBudget("kick"))
end
w.env.GetNetStats=function() error("offline") end
ns.PulseEvent("PLAYER_ENTERING_WORLD") assert(not ns.ResponseBudget("strike"))
w.clean() print("Recital privacy passed.")
