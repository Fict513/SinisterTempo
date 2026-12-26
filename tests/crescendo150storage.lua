local make=dofile("tests/crescendo150client.lua")
local w=make()
local rows=w.seed()
local x=rows[1]
assert(type(x.choice3)=="number" and x.family==7)
x.choice3=math.huge
rows[2].choice3=-123
rows[3].choice3=0/0
rows[4].choice3={}
rows[5].choice3="not a measurement"
rows[6].choice3=rows[6].choice3+9
rows[7].choice3=rows[7].choice3+.1
rows[8].family=nil
rows[9].name="private"
rows[9].guid="private"
rows[10].family="Sword"
w.ns.InitPlaybook()
rows=w.ns.db.playbook.rows
assert(#rows==23)
for i=1,8 do assert(not rows[i].choice3) end
for _,r in ipairs(rows) do
    for k,v in pairs(r) do
        assert(type(v)~="table" and k~="guid" and k~="name" and k~="hp" and k~="history")
    end
end
w.mid()
assert(w.status().confidence=="Learning")
w.finish()
print("Crescendo restore rejects malformed measurements and strips private or unrelated columns.")
