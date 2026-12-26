local w,ns,m=dofile("tests/maestro130client.lua")()
for i=1,4 do
    ns.MeterEvent("PLAYER_REGEN_ENABLED",i*10)
    ns.MeterEvent("PLAYER_STARTED_MOVING",i*10+1)
    ns.MeterEvent("PLAYER_STOPPED_MOVING",i*10+6)
    if i<4 then assert(ns.ReturnGap(2)==2) end
    ns.MeterEvent("PLAYER_REGEN_DISABLED",i*10+7)
end
assert(ns.ReturnGap(2)==5 and ns.ReturnGap(6)==6)
ns.MeterEvent("PLAYER_DEAD",49)
assert(ns.ReturnGap(2)==2)
w.clean() print("Opus transition passed.")
