local w,ns,m=dofile("tests/maestro130client.lua")()
local x=ns.StageExport()
ns.CrescendoCommand("shadow") w.command("stage soft")
ns.db.fieldHUD=true
assert(ns.StageExport()==x)
w.command("design") w.clickKey("share15")
assert(ns.studio.page=="shareView" and ns.studio.box:GetText()==x)
w.clean() print("Opus privacy passed.")
