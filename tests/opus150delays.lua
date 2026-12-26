local w,ns,m=dofile("tests/maestro130client.lua")()
local data={pair="101/102",level=24,main=80,speed=2.5,cp=3,energy=90,hp=1000,talents={efficient=1},known={slice=true}}
local f={elapsed=30,rows={}}
for j=1,20 do
    f.rows[j]={at=j,key="strike",actual="strike",cp=3,energy=90,targetHP=1200-j*40,segment=j<=10 and 0 or 1,model=data}
end
ns.VirtuosoFight(f)
f.rows[2].delay=2 f.rows[3].delay=2.5 f.rows[3].reason="POOL"
local a=ns.FightTimeline(f)
assert(a.slow==1 and a.delay==.5 and a.tip:match("responses"))
w.clean() print("Opus delays passed.")
