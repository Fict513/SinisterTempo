local w,ns,m=dofile("tests/maestro130client.lua")()
ns.Arrange()
local f=ns.handles[1]
f.scripts.OnDragStart(f)
f.cx,f.cy=f.x-2500,f.y+1200
f.scripts.OnDragStop(f)
assert(ns.db.stage.queueX==-500 and ns.db.stage.queueY==500)
w.combat=true w.event("PLAYER_REGEN_DISABLED")
assert(not ns.arranging and not f:IsShown())
w.clean() print("Opus clamp passed.")
