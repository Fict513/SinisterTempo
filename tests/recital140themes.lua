local w,ns,m=dofile("tests/maestro130client.lua")()
for _,k in ipairs({"orchid","jade","accessible","ember","classic","frost"}) do
    w.command("theme "..k)
    assert(ns.db.vTheme==k)
    local a,b=ns.ReadStage(ns.StageExport())
    assert(a and b.theme==k)
end
w.command("theme unsafe")
assert(ns.db.vTheme=="frost")
w.clean() print("Recital themes passed.")
