local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("encore")
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
for cmd in pairs(ns.EncoreViews) do w.command(cmd) assert(not ns.studio:IsVisible(),cmd) end
assert(not ns.BatchCompare() and not ns.EventAlternative("evis") and not ns.StageEdit("vertical"))
assert(not ns.OutfitEdit("clear") and not ns.OutfitResult())
w.clean() print("Recital lock passed.")
