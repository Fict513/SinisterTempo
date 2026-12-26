local w=dofile("tests/encore140client.lua")()
local ns=w.ns
w.command("playbook on")
local t=w.kill(1752)
assert(not t.rows[1] and t.deficit:find("Backstab 0") and t.deficit:find("Strike 1"),t.deficit)
assert(t.experiment:find("Backstab"),t.experiment)
t=w.seed(9)
local x=t.rows[1]
assert(x.countA==5 and x.countB==4 and x.needA==1 and x.needB==2 and not x.winner)
assert(t.experiment:find("Sinister Strike") and t.deficit:find("(+2)",1,true),t.experiment)
local u=ns.EncoreSummary()
assert(u.deficit:find("(+7)",1,true) and u.deficit:find("(+8)",1,true))
w.command("dagger off")
assert(not ns.PlaybookSummary().experiment:find("Backstab"))
local sword=dofile("tests/playbook130client.lua")({fight="level",levelDirect=false,dagger=false,autoFinish=true})
sword.command("playbook on")
sword.kill()
local row=sword.ns.db.playbook.rows[1]
row.spender,row.cp="evis",3
sword.ns.InitPlaybook()
t=sword.ns.PlaybookSummary()
assert(not t.rows[1] and t.experiment:find("Slice and Dice") and t.deficit:find("Eviscerate 1"))
assert(t.deficit:find("Slice and Dice 0"))
print("Playbook shows one-sided counts, both deficits and a legal next experiment.")
