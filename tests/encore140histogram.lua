local w=dofile("tests/encore140client.lua")()
local ns=w.ns
w.command("playbook on")
w.group=true
for i=1,3 do w.begin() w.finish() end
w.group=false
w.begin()
w.event("PLAYER_TARGET_CHANGED")
w.finish()
local t=ns.PlaybookSummary()
assert(t.rejected==4 and t.histogram["Solo pulls only."]==3 and t.histogram["Target changed during combat."]==1)
assert(t.skips:find("Solo pulls") and ns.EncoreSummary().skips==t.skips)
t.histogram["Solo pulls only."]=99
assert(ns.PlaybookSummary().histogram["Solo pulls only."]==3)
w.check("list","Skipped 3")
assert(not ns.db.playbook.histogram)
ns.InitPlaybook()
assert(ns.PlaybookSummary().rejected==0 and not next(ns.PlaybookSummary().histogram))
print("Playbook session skip counts, leading reason, isolation and reset passed.")
