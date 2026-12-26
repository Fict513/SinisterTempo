local w,ns,m=dofile("tests/maestro130client.lua")()
for cmd,page in pairs(ns.EncoreViews) do
    w.command(cmd)
    assert(ns.studio:IsVisible() and ns.studio.page==page,cmd)
end
w.clickKey("encoreHome")
w.clickKey("encoreToggle")
assert(ns.EncoreSummary().enabled and ns.EncoreSummary().learning)
w.clickKey("recordToggle")
assert(not ns.EncoreSummary().enabled and not ns.EncoreSummary().learning)
w.clean() print("Recital tour passed.")
