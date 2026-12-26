local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("arrange")
assert(ns.arranging and #ns.handles==6)
for j,k in ipairs({"queue","note","bar","badge","swing"}) do
    local f=ns.handles[j]
    f.scripts.OnDragStart(f)
    f.cx,f.cy=f.x+10*j,f.y-10*j
    f.scripts.OnDragStop(f)
    assert(ns.db.stage[k.."X"]==10*j and ns.db.stage[k.."Y"]==-10*j)
end
w.click(ns.handles[6],"LeftButton")
assert(not ns.arranging)
w.clean() print("Opus drag passed.")
