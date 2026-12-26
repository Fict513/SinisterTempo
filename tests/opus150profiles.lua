local w,ns,m=dofile("tests/maestro130client.lua")()
for _,k in ipairs({"apex","compact","momentum","advanced","training","predictive","minimal"}) do
    ns.db.layoutMode=k
    local code=assert(ns.StageExport())
    local a=assert(ns.ReadStage(code))
    assert(a.layoutMode==k)
    assert(ns.ScenePreset("level"))
end
w.clean() print("All HUD profiles export and accept scene changes.")
