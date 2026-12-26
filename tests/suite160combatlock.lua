local w,ns,m=dofile("tests/maestro130client.lua")()
w.combat=true w.event("PLAYER_REGEN_DISABLED")
for cmd in pairs(ns.DeckViews) do w.command(cmd) end
w.command("cadence on") w.command("cockpit on") w.command("optimize boss")
assert(not m.job and not ns.db.contextHUD and not (ns.db.playbook and ns.db.playbook.crescendo) and not ns.studio)
w.clean() print("Cadence combatlock passed.")
