-- Every cast and kill uses the event recorder. No fabricated comparison
-- row or hook provides the winner or modifies a snapshot.
local w=dofile("tests/encore140client.lua")()
local ns=w.ns
w.command("playbook on")
for i=1,13 do
    w.kill(53,14)
    w.kill(1752,10)
end
w.begin()
assert(w.icon()==53 and not w.last.encoreKey)
w.finish()
w.command("encore on")
w.begin()
local s=w.last
assert(w.icon()==1752 and w.reason=="BUILD" and s.encoreKey=="strike",ns.EncoreSummary().why)
assert(s.playbookReason:find("25%%") and s.playbookCue:find("13/13") and s.playbookReason:find("cycle time"))
assert(s.plan.first==w.key and s.planSuperseded and not s.routes and not s.encounterPlan and not s.nextMove)
assert(ns.EncoreSummary().changes==1 and ns.db.threshold==3 and ns.db.dagger)
w.cast(1752)
w.cp,w.energy=1,60
w.event("UNIT_POWER_UPDATE","player","COMBO_POINTS")
assert(not w.last.encoreKey)
w.finish()
w.command("encore off")
w.begin()
assert(w.icon()==53 and not w.last.encoreKey)
w.finish()
assert(w.protectedOps+w.forbiddenCalls+w.sentToBars==0)
print("Encore changed an actual TOC icon on strong matched ties only with separate consent.")
