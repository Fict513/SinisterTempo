local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("stage swings")
local s={melee=true,swingDelay=1.5,offDelay=.5,model={speed=2,offSpeed=1}}
ns.ShowSwingBars(w.env.UIParent,s,1,1)
local h=ns.swingHUD
assert(h:IsShown() and h[1].fill:IsShown() and h[2].fill:IsShown())
w.time=w.time+.7 h.scripts.OnUpdate(h)
assert(h[1].fill:IsShown() and not h[2].fill:IsShown())
w.time=w.time+1 h.scripts.OnUpdate(h)
assert(not h:IsShown() and not h.scripts.OnUpdate)
w.clean() print("Opus bars passed.")
