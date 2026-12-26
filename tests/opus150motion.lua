local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("stage swings")
local s={melee=true,swingDelay=1.5,offDelay=.5,model={speed=2,offSpeed=1}}
ns.ShowSwingBars(w.env.UIParent,s,1,1)
local h=ns.swingHUD
ns.db.motion=false h.scripts.OnUpdate(h)
assert(h[1].w==h.width)
s.ccRisk=true ns.ShowSwingBars(w.env.UIParent,s,1,1)
assert(not h:IsShown())
w.clean() print("Opus motion passed.")
