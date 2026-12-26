local w,ns,m=dofile("tests/maestro130client.lua")()
local blade=ns.db.blade
assert(ns.ScenePreset("dungeon") and ns.db.preset=="pack" and ns.db.packStrategy=="cleave")
assert(ns.ScenePreset("raid") and ns.db.preset=="boss" and ns.db.layoutMode=="advanced")
assert(ns.ScenePreset("level") and ns.db.fight=="level" and ns.db.goal=="xp")
assert(ns.db.blade==blade and not ns.ScenePreset("wrong"))
w.clean() print("Opus preset passed.")
