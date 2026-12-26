local make=dofile("tests/crescendo150client.lua")
local w=make()
w.seed()
local s=w.mid()
for health=50,100,10 do
    w.player=health
    for energy=50,100,10 do
        s.energy=energy
        w.ns.CrescendoChoice(s,"strike","BUILD",nil,w.time)
    end
end
assert(w.status().comparisons==24 and w.status().why:find("Comparison budget"))
w.finish()
local db=w.ns.db.playbook
local sample=db.failures[1]
assert(sample and sample.kind=="failed")
for i=2,140 do
    local x={}
    for k,v in pairs(sample) do x[k]=v end
    x.name="private"
    db.failures[i]=x
end
db.failures[137].date=sample.date-22*86400
db.failures[138].kind="other"
db.failures[139].setup="invalid"
db.failures[140].family=nil
w.ns.InitPlaybook()
assert(#w.ns.db.playbook.failures==124 and not w.ns.db.playbook.failures[1].name)
print("Shadow evaluation and the separately validated negative-outcome ledger remain bounded.")
