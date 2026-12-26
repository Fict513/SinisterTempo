local w,ns,m=dofile("tests/maestro130client.lua")()
w.env.UnitLevel=function() return 24 end
w.command("pathfinder a")
local function wait(n,event) w.time=w.time+n ns.JourneyEvent(event) end
wait(5,"PLAYER_STARTED_MOVING")
wait(12,"PLAYER_REGEN_DISABLED")
wait(11,"PLAYER_DEAD")
wait(8,"PLAYER_ALIVE")
wait(4,"PLAYER_STOPPED_MOVING")
local r=ns.JourneyRows()[1]
assert(r.combat==11 and r.dead==8 and r.travel==16 and r.other==5 and r.deaths==1 and r.seconds==40)
w.clean() print("Recital timing passed.")
