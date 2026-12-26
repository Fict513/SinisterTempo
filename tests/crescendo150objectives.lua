local make=dofile("tests/crescendo150client.lua")
local w=make()
assert(w.status().objective=="Adaptive")
for _,name in ipairs({"Velocity","Survivor","Assassin","Adaptive"}) do
    w.command("crescendo objective "..name)
    assert(w.status().objective==name and not w.ns.db.playbook)
end
w.command("crescendo assassin")
w.command("crescendo objective bogus")
assert(w.status().objective=="Assassin")
w.command("crescendo shadow")
w.begin()
w.command("crescendo survivor")
assert(w.status().objective=="Assassin" and w.ns.db.goal=="xp")
w.finish()
w.ns.db.crescendoObjective={}
w.ns.InitPlaybook()
assert(w.status().objective=="Adaptive")
print("Four objectives work independently of live consent and leave the base goal unchanged.")
