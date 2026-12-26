local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("lab demo")
local a,s=ns.RankTests()
assert(s=="Practice data" and #a==3 and a[1].dps>0 and a[1].rank==1)
local opt=ns.apex.options
opt.talents={efficient=2,sliceTalent=3,lethality=4}
local b=ns.RankTests()
assert(#b==1 and b[1].rank==5 and opt.talents.lethality==4)
ns.apex.source="Recent sample"
opt.talents={}
assert(#ns.RankTests()==0)
w.clean()
print("Maestro ranks checks passed.")
