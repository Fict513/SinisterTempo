local w,ns,m=dofile("tests/maestro130client.lua")()
for _,id in ipairs({23339,23341}) do
    local s={boss=ns.roster[11983]}
    ns.BossCast(s,id,nil,w.time*1000) assert(not s.mechanic)
    ns.BossCast(s,id,nil,(w.time+1)*1000)
    assert(s.mechanic and s.planExpiry==w.time+1 and not s.interruptible)
    local wrong={boss=ns.roster[12017]}
    ns.BossCast(wrong,id,nil,(w.time+1)*1000) assert(not wrong.mechanic)
end
w.clean() print("Recital buffet passed.")
