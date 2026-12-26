local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("design")
w.combat=true w.event("PLAYER_REGEN_DISABLED")
assert(not ns.studio:IsShown() and not ns.Arrange() and not ns.ScenePreset("raid"))
for k in pairs(ns.AtriumViews) do ns.AtriumCommand(k,"") end
assert(not ns.studio:IsShown() and not ns.arranging)
w.clean() print("Opus lock passed.")
