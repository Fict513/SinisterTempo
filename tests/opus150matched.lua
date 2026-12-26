local w,ns,m=dofile("tests/maestro130client.lua")()
local data={pair="101/102",level=24,main=80,speed=2.5,cp=3,energy=90,hp=1000,talents={efficient=1},known={slice=true}}
local f={elapsed=30,rows={}}
for j=1,20 do
    f.rows[j]={at=j,key="strike",actual="strike",cp=3,energy=90,targetHP=1200-j*40,segment=j<=10 and 0 or 1,model=data}
end
ns.VirtuosoFight(f)
local mix=ns.NewMix(data,"Replay")
ns.ChangeMix("main+")
assert(ns.BatchCompare().n==1)
mix.origin.level=25
assert(ns.BatchCompare().unmatched==1)
mix.origin.level=24 mix.origin.talents.efficient=2
assert(ns.BatchCompare().unmatched==1)
w.clean() print("Opus matched passed.")
